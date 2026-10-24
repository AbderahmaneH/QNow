// Typed access to the function's environment. Hosted projects inject
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY automatically; everything else is
// set with `supabase secrets set` (see supabase/functions/.env.example).

export type EnvSource = (name: string) => string | undefined;

const fromDeno: EnvSource = (name) => Deno.env.get(name);

export function optional(name: string, source: EnvSource = fromDeno): string | undefined {
  const value = source(name)?.trim();
  return value ? value : undefined;
}

export function required(name: string, source: EnvSource = fromDeno): string {
  const value = optional(name, source);
  if (!value) throw new Error(`Missing environment variable ${name}`);
  return value;
}

export function isProduction(source: EnvSource = fromDeno): boolean {
  return optional('APP_ENV', source) === 'production';
}

export function supabaseUrl(source: EnvSource = fromDeno): string {
  return required('SUPABASE_URL', source).replace(/\/+$/, '');
}

// SUPABASE_* names are reserved for platform-injected values, so a manually
// provided key (e.g. a new-style secret key) goes in SERVICE_KEY.
export function serviceKey(source: EnvSource = fromDeno): string {
  const key = optional('SUPABASE_SERVICE_ROLE_KEY', source) ?? optional('SERVICE_KEY', source);
  if (!key) throw new Error('Missing SUPABASE_SERVICE_ROLE_KEY (or SERVICE_KEY)');
  return key;
}

export function publicBookingUrl(source: EnvSource = fromDeno): string {
  return required('PUBLIC_BOOKING_URL', source).replace(/\/+$/, '');
}
