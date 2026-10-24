import type { Rpc } from '../_shared/db.ts';
import { ApiError } from '../_shared/errors.ts';
import type { Logger } from '../_shared/log.ts';
import type { MessageProvider, OutboundMessage, SendResult } from '../_shared/messaging/types.ts';

export {
  assert,
  assertEquals,
  assertExists,
  assertMatch,
  assertRejects,
  assertStringIncludes,
} from 'jsr:@std/assert@1.0.19';

export interface RpcCall {
  fn: string;
  args: Record<string, unknown>;
}

// A fake Rpc: each function name maps to a value or a function of the args.
export function fakeRpc(
  handlers: Record<string, unknown | ((args: Record<string, unknown>) => unknown)>,
): Rpc & { calls: RpcCall[] } {
  const calls: RpcCall[] = [];
  const rpc = (async (fn: string, args: Record<string, unknown> = {}) => {
    calls.push({ fn, args });
    if (!(fn in handlers)) throw new Error(`unexpected rpc ${fn}`);
    const handler = handlers[fn];
    const value = typeof handler === 'function'
      ? await (handler as (a: Record<string, unknown>) => unknown)(args)
      : handler;
    if (value instanceof ApiError) throw value;
    return value;
  }) as Rpc & { calls: RpcCall[] };
  rpc.calls = calls;
  return rpc;
}

export const silentLog: Logger & { lines: string[] } = Object.assign(
  {
    info() {},
    warn() {},
    error() {},
    report: () => Promise.resolve(),
  },
  { lines: [] as string[] },
);

export function recordingProvider(
  name: string,
  respond: (message: OutboundMessage) => SendResult = () => ({ ok: true, providerMessageId: `${name}-1` }),
): MessageProvider & { sent: OutboundMessage[] } {
  const sent: OutboundMessage[] = [];
  return {
    name,
    sent,
    send(message) {
      sent.push(message);
      return Promise.resolve(respond(message));
    },
  };
}

export function request(path: string, init: RequestInit & { json?: unknown } = {}): Request {
  const headers = new Headers(init.headers);
  let body = init.body;
  if (init.json !== undefined) {
    headers.set('content-type', 'application/json');
    body = JSON.stringify(init.json);
  }
  return new Request(`http://localhost/functions/v1/${path}`, { ...init, headers, body });
}
