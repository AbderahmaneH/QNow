import type { Rpc } from './db.ts';
import { ApiError } from './errors.ts';

export interface Limit {
  key: string;
  max: number;
  windowSeconds: number;
}

// Counts one hit against every limit; throws 429 if any is exceeded.
// null entries (e.g. a per-IP limit when the IP is unknown) are skipped.
export async function enforceRateLimits(rpc: Rpc, limits: (Limit | null)[]): Promise<void> {
  for (const limit of limits) {
    if (!limit) continue;
    const allowed = await rpc<boolean>('check_rate_limit', {
      p_key: limit.key,
      p_max: limit.max,
      p_window_seconds: limit.windowSeconds,
    });
    if (!allowed) {
      throw new ApiError(429, 'rate_limited', 'Too many requests. Please wait a moment and try again.');
    }
  }
}
