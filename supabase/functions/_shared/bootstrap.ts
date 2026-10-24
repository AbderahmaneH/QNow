import { type EnvSource, isProduction, optional } from './env.ts';
import type { CorsConfig } from './http.ts';
import { createLogger, type Logger } from './log.ts';

const fromDeno: EnvSource = (name) => Deno.env.get(name);

// Browsers may call the public functions only from the booking web app.
export function corsFromEnv(env: EnvSource = fromDeno): CorsConfig {
  const origins = new Set<string>();
  const site = optional('PUBLIC_BOOKING_URL', env);
  if (site) origins.add(new URL(site).origin);
  for (const extra of (optional('ALLOWED_ORIGINS', env) ?? '').split(',')) {
    if (extra.trim()) origins.add(new URL(extra.trim()).origin);
  }
  if (!isProduction(env)) {
    origins.add('http://127.0.0.1:5173');
    origins.add('http://localhost:5173');
  }
  return { allowedOrigins: [...origins] };
}

export function loggerFor(functionName: string, env: EnvSource = fromDeno): Logger {
  return createLogger(functionName, {
    sentryDsn: optional('SENTRY_DSN', env),
    environment: optional('APP_ENV', env) ?? 'development',
  });
}

export async function sha256Hex(value: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}
