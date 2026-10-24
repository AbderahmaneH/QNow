import { importPKCS8, SignJWT } from '../deps.ts';
import type { MessageProvider, SendResult } from './types.ts';

// Push notifications through Firebase Cloud Messaging (HTTP v1 API).
// FCM_SERVICE_ACCOUNT_JSON is the service-account key file from your Firebase
// project (Project settings > Service accounts), pasted as one JSON string.

export interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
}

const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

export function createFcmProvider(
  account: ServiceAccount,
  fetchImpl: typeof fetch = fetch,
  now: () => number = Date.now,
): MessageProvider {
  const tokenUri = account.token_uri ?? 'https://oauth2.googleapis.com/token';
  let cached: { token: string; expiresAt: number } | null = null;

  async function accessToken(): Promise<string> {
    if (cached && cached.expiresAt - 60_000 > now()) return cached.token;
    const key = await importPKCS8(account.private_key, 'RS256');
    const assertion = await new SignJWT({ scope: SCOPE })
      .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
      .setIssuer(account.client_email)
      .setAudience(tokenUri)
      .setIssuedAt(Math.floor(now() / 1000))
      .setExpirationTime(Math.floor(now() / 1000) + 3600)
      .sign(key);
    const res = await fetchImpl(tokenUri, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
    });
    const body = await res.json() as { access_token?: string; expires_in?: number; error?: string };
    if (!res.ok || !body.access_token) throw new Error(`fcm auth failed: ${body.error ?? res.status}`);
    cached = { token: body.access_token, expiresAt: now() + (body.expires_in ?? 3600) * 1000 };
    return cached.token;
  }

  return {
    name: 'fcm',
    async send(message): Promise<SendResult> {
      let res: Response;
      try {
        res = await fetchImpl(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
          method: 'POST',
          headers: { Authorization: `Bearer ${await accessToken()}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            message: {
              token: message.to,
              notification: { title: message.title ?? '', body: message.text },
              data: message.data ?? {},
              // Must match the channel the app creates (lib/services/push_service.dart).
              android: { priority: 'HIGH', notification: { channel_id: 'bookings' } },
              apns: { payload: { aps: { sound: 'default' } } },
            },
          }),
        });
      } catch (error) {
        return { ok: false, error: `fcm network error: ${error}`, retryable: true };
      }
      const body = await res.json().catch(() => ({})) as {
        name?: string;
        error?: { status?: string; message?: string; details?: { errorCode?: string }[] };
      };
      if (res.ok) return { ok: true, providerMessageId: body.name };

      const errorCode = body.error?.details?.find((d) => d.errorCode)?.errorCode ?? body.error?.status;
      const invalidRecipient = errorCode === 'UNREGISTERED' || errorCode === 'INVALID_ARGUMENT' ||
        res.status === 404;
      return {
        ok: false,
        error: `fcm ${res.status} ${errorCode ?? ''}: ${body.error?.message ?? 'request failed'}`.trim(),
        retryable: !invalidRecipient && (res.status === 429 || res.status >= 500),
        invalidRecipient,
      };
    },
  };
}
