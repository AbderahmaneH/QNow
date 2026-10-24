import { createClient } from './deps.ts';
import { fromDatabaseError, type PostgrestLikeError } from './errors.ts';
import { serviceKey, supabaseUrl } from './env.ts';

// The only database access the functions need: calling RPCs as service_role.
// Handlers take this interface so tests can pass a fake.
export type Rpc = <T = unknown>(fn: string, args?: Record<string, unknown>) => Promise<T>;

export function createServiceRpc(): Rpc {
  const client = createClient(supabaseUrl(), serviceKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  return async <T>(fn: string, args: Record<string, unknown> = {}) => {
    const { data, error } = await client.rpc(fn, args);
    if (error) throw fromDatabaseError(error as PostgrestLikeError);
    return data as T;
  };
}
