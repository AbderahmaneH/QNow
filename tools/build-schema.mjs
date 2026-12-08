// Concatenates supabase/migrations into supabase/schema.sql: one file you can
// paste into the Supabase SQL editor instead of using the CLI.
import fs from 'node:fs';
import path from 'node:path';

const dir = path.join('supabase', 'migrations');
const files = fs.readdirSync(dir).filter((f) => f.endsWith('.sql')).sort();
let out = `-- QNow database, generated from supabase/migrations by \`npm run db:schema\`.\n` +
  `-- Paste into Supabase > SQL Editor on a NEW project and run once.\n` +
  `-- Do not edit by hand: change the migrations and regenerate.\n`;
for (const f of files) {
  out += `\n-- ===========================================================================\n-- ${f}\n` +
    `-- ===========================================================================\n` +
    fs.readFileSync(path.join(dir, f), 'utf8').replace(/\r\n/g, '\n');
}
fs.writeFileSync(path.join('supabase', 'schema.sql'), out);
console.log(`supabase/schema.sql written from ${files.length} migrations`);
