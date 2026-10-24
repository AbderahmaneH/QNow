// Docker-free database check: applies supabase/migrations + seed.sql to an in-memory
// Postgres (PGlite) with a minimal Supabase shim, then runs supabase/tests (pgTAP).
// The real check is `npm run db:test` (Supabase CLI + Docker), which CI runs.
//
// Usage: node tools/db-test-lite/run.mjs [repoRoot] [migrate|seed|test|sql] [filter|sqlFile]
import { PGlite } from '@electric-sql/pglite';
import { btree_gist } from '@electric-sql/pglite/contrib/btree_gist';
import { pgcrypto } from '@electric-sql/pglite/contrib/pgcrypto';
import { pgtap } from '@electric-sql/pglite-pgtap';
import fs from 'node:fs';
import path from 'node:path';

const repo = process.argv[2] || '.';
const mode = process.argv[3] || 'test';
const filter = process.argv[4] || '';
const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));

const db = new PGlite({ extensions: { btree_gist, pgcrypto, pgtap } });

function lineOf(sql, pos) {
  if (!pos) return '';
  const before = sql.slice(0, Number(pos));
  const line = before.split('\n').length;
  return ` (line ${line}: ${sql.split('\n')[line - 1]?.trim()})`;
}

async function run(file, sql) {
  try {
    return await db.exec(sql);
  } catch (e) {
    console.error(`\n✗ ${file}: ${e.message}${lineOf(sql, e.position)}`);
    if (e.detail) console.error('  detail:', e.detail);
    if (e.hint) console.error('  hint:', e.hint);
    if (e.where) console.error('  where:', e.where);
    process.exit(1);
  }
}

await run('shim', fs.readFileSync(path.join(here, 'supabase_shim.sql'), 'utf8'));

const migDir = path.join(repo, 'supabase', 'migrations');
for (const f of fs.readdirSync(migDir).filter((f) => f.endsWith('.sql')).sort()) {
  await run(f, fs.readFileSync(path.join(migDir, f), 'utf8'));
  console.log(`✓ migration ${f}`);
}
if (mode === 'migrate') process.exit(0);

await run('seed.sql', fs.readFileSync(path.join(repo, 'supabase', 'seed.sql'), 'utf8'));
console.log('✓ seed.sql');
if (mode === 'sql') {
  const sql = fs.readFileSync(filter, 'utf8');
  for (const stmt of sql.split(/;\s*\n-- next\s*\n/)) {
    try {
      const r = await db.query(stmt);
      console.log('--', stmt.trim().split('\n')[0]);
      console.table(r.rows.slice(0, 40));
    } catch (e) { console.error('ERR', e.message, e.detail || ''); }
  }
  process.exit(0);
}
if (mode === 'seed') {
  const r = await db.query(`select b.slug, b.business_type, b.timezone,
      (select count(*) from staff s where s.business_id = b.id) staff,
      (select count(*) from services s where s.business_id = b.id) services,
      (select count(*) from customers c where c.business_id = b.id) customers,
      (select count(*) from appointments a where a.business_id = b.id) appts,
      (select count(*) from reminders r where r.business_id = b.id) msgs
    from businesses b order by 1`);
  console.table(r.rows);
  process.exit(0);
}

// pgTAP: each test file runs in its own transaction and rolls back.
const testDir = path.join(repo, 'supabase', 'tests');
let failed = 0;
let passed = 0;
for (const f of fs.readdirSync(testDir).filter((f) => f.endsWith('.sql') && f.includes(filter)).sort()) {
  const sql = fs.readFileSync(path.join(testDir, f), 'utf8');
  let results;
  try {
    results = await db.exec(sql);
  } catch (e) {
    console.error(`\n✗ ${f} crashed: ${e.message}${lineOf(sql, e.position)}`);
    if (e.detail) console.error('  detail:', e.detail);
    if (e.where) console.error('  where:', e.where);
    await db.exec('rollback').catch(() => {});
    failed++;
    continue;
  }
  const lines = [];
  for (const r of results) {
    for (const row of r.rows) {
      for (const v of Object.values(row)) {
        if (typeof v === 'string' && /^(ok|not ok|#|1\.\.)/.test(v.trimStart())) lines.push(v);
      }
    }
  }
  const bad = lines.filter((l) => l.startsWith('not ok'));
  const planLine = lines.find((l) => /^1\.\.\d+/.test(l));
  const okCount = lines.filter((l) => l.startsWith('ok')).length;
  const planned = planLine ? Number(planLine.slice(3)) : NaN;
  const planMismatch = planned !== okCount + bad.length;
  passed += okCount;
  failed += bad.length + (planMismatch ? 1 : 0);
  console.log(`${bad.length || planMismatch ? '✗' : '✓'} ${f}: ${okCount}/${planned} ok`);
  for (const l of lines) {
    if (l.startsWith('not ok') || (l.startsWith('#') && bad.length)) console.log('   ' + l.split('\n').join('\n   '));
  }
  if (planMismatch) {
    console.log(`   plan mismatch: planned ${planned}, ran ${okCount + bad.length}`);
    if (process.env.TAP_DEBUG) for (const l of lines) console.log('   | ' + l.split('\n')[0]);
  }
}
console.log(`\n${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
