import { ApiError } from './errors.ts';
import type { Logger } from './log.ts';

const MAX_BODY_BYTES = 16 * 1024;

export interface CorsConfig {
  allowedOrigins: string[];
}

export function corsHeaders(req: Request, cors: CorsConfig): Record<string, string> {
  const origin = req.headers.get('origin');
  const headers: Record<string, string> = {
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'content-type, apikey, authorization, x-client-info, x-manage-token',
    'Access-Control-Max-Age': '86400',
    Vary: 'Origin',
  };
  if (origin && cors.allowedOrigins.includes(origin)) {
    headers['Access-Control-Allow-Origin'] = origin;
  }
  return headers;
}

export function json(body: unknown, status = 200, headers: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      ...headers,
    },
  });
}

export function errorResponse(error: ApiError, headers: Record<string, string> = {}): Response {
  const extra: Record<string, string> = error.status === 429 ? { 'Retry-After': '60' } : {};
  return json({ error: { code: error.code, message: error.message } }, error.status, { ...headers, ...extra });
}

export async function readJson(req: Request): Promise<unknown> {
  const type = req.headers.get('content-type') ?? '';
  if (!type.includes('application/json')) {
    throw new ApiError(415, 'unsupported_media_type', 'Send JSON.');
  }
  const length = Number(req.headers.get('content-length') ?? '0');
  if (length > MAX_BODY_BYTES) throw new ApiError(413, 'payload_too_large');
  const text = await req.text();
  if (text.length > MAX_BODY_BYTES) throw new ApiError(413, 'payload_too_large');
  try {
    return JSON.parse(text);
  } catch {
    throw new ApiError(400, 'invalid_json');
  }
}

// The caller's IP as seen by the Supabase edge, used only as a rate-limit key.
// null when unknown: callers then skip per-IP limits rather than putting every
// such visitor into one shared bucket.
export function clientIp(req: Request): string | null {
  const forwarded = req.headers.get('x-forwarded-for')?.split(',')[0]?.trim();
  return forwarded || req.headers.get('cf-connecting-ip') || req.headers.get('x-real-ip') || null;
}

// Path segments after the function name: /functions/v1/<fn>/a/b -> ['a', 'b'].
export function routeSegments(req: Request, functionName: string): string[] {
  const parts = new URL(req.url).pathname.split('/').filter(Boolean);
  const index = parts.indexOf(functionName);
  return index === -1 ? parts : parts.slice(index + 1);
}

// Wraps a handler with CORS, error mapping and logging.
export function serveJson(
  handler: (req: Request) => Promise<Response>,
  options: { cors: CorsConfig; log: Logger },
): (req: Request) => Promise<Response> {
  return async (req) => {
    const cors = corsHeaders(req, options.cors);
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    try {
      const res = await handler(req);
      for (const [key, value] of Object.entries(cors)) res.headers.set(key, value);
      return res;
    } catch (error) {
      if (error instanceof ApiError) {
        if (error.status >= 500) {
          options.log.error('request failed', { code: error.code, path: new URL(req.url).pathname });
        }
        return errorResponse(error, cors);
      }
      options.log.error('unhandled error', { error: String(error), path: new URL(req.url).pathname });
      await options.log.report(error);
      return errorResponse(new ApiError(500, 'internal_error', 'Something went wrong. Please try again.'), cors);
    }
  };
}

export function constantTimeEqual(a: string, b: string): boolean {
  const enc = new TextEncoder();
  const x = enc.encode(a);
  const y = enc.encode(b);
  let diff = x.length ^ y.length;
  for (let i = 0; i < Math.max(x.length, y.length); i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}
