// send-push: delivers one row of public.notifications to the user's devices
// through Firebase Cloud Messaging (HTTP v1).
//
// Called by the database (trigger public._dispatch_push, via pg_net) with
//   POST { "notification_id": 123 }   header  x-qnow-secret: <PUSH_WEBHOOK_SECRET>
// Deploy with --no-verify-jwt: the shared secret is the authentication.
//
// Secrets (supabase secrets set ...):
//   PUSH_WEBHOOK_SECRET      long random string, same as Vault secret qnow_push_secret
//   FCM_SERVICE_ACCOUNT      the Firebase service-account JSON (one line)
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.

import { createClient } from "npm:@supabase/supabase-js@2.49.4";

const ANDROID_CHANNEL_ID = "qnow_queue";

interface ServiceAccount {
  project_id: string;
  client_email: string;
  private_key: string;
}

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

function timingSafeEqual(a: string, b: string): boolean {
  const ea = new TextEncoder().encode(a);
  const eb = new TextEncoder().encode(b);
  if (ea.length !== eb.length) return false;
  let diff = 0;
  for (let i = 0; i < ea.length; i++) diff |= ea[i] ^ eb[i];
  return diff === 0;
}

function base64url(input: ArrayBuffer | Uint8Array | string): string {
  const bytes = typeof input === "string"
    ? new TextEncoder().encode(input)
    : input instanceof Uint8Array
    ? input
    : new Uint8Array(input);
  let bin = "";
  for (const b of bytes) bin += String.fromCharCode(b);
  return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function pemToDer(pem: string): ArrayBuffer {
  const b64 = pem
    .replace(/-----BEGIN [^-]+-----/, "")
    .replace(/-----END [^-]+-----/, "")
    .replace(/\\n/g, "")
    .replace(/\s+/g, "");
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out.buffer;
}

// Google OAuth access token for FCM, cached while the function instance lives.
let cachedToken: { value: string; expiresAt: number } | null = null;

async function getAccessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expiresAt - 60 > now) return cachedToken.value;

  const header = { alg: "RS256", typ: "JWT" };
  const claims = {
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  };
  const unsigned = `${base64url(JSON.stringify(header))}.${base64url(JSON.stringify(claims))}`;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToDer(sa.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned));
  const assertion = `${unsigned}.${base64url(signature)}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  if (!res.ok) throw new Error(`oauth ${res.status}: ${await res.text()}`);
  const data = await res.json();
  cachedToken = { value: data.access_token, expiresAt: now + Number(data.expires_in ?? 3600) };
  return cachedToken.value;
}

type SendResult = "sent" | "invalid_token" | "error";

async function sendToToken(
  sa: ServiceAccount,
  accessToken: string,
  token: string,
  n: { id: number; kind: string; title: string; body: string; data: Record<string, unknown> },
): Promise<{ result: SendResult; error?: string }> {
  // FCM data values must be strings.
  const data: Record<string, string> = { notification_id: String(n.id), kind: n.kind };
  for (const [k, v] of Object.entries(n.data ?? {})) data[k] = v == null ? "" : String(v);

  const urgent = n.kind === "your_turn" || n.kind === "almost_turn";
  const message = {
    message: {
      token,
      notification: { title: n.title, body: n.body },
      data,
      android: {
        priority: "high",
        ttl: urgent ? "900s" : "3600s",
        collapse_key: String(data.entry_id ?? n.id),
        notification: {
          channel_id: ANDROID_CHANNEL_ID,
          tag: String(data.entry_id ?? n.id),
          sound: "default",
          default_vibrate_timings: true,
          notification_priority: urgent ? "PRIORITY_MAX" : "PRIORITY_HIGH",
          visibility: "PUBLIC",
        },
      },
      apns: {
        headers: { "apns-priority": "10" },
        payload: { aps: { sound: "default", "thread-id": String(data.queue_id ?? "qnow") } },
      },
    },
  };

  const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
    method: "POST",
    headers: { Authorization: `Bearer ${accessToken}`, "Content-Type": "application/json" },
    body: JSON.stringify(message),
  });
  if (res.ok) return { result: "sent" };

  const text = await res.text();
  // 404 UNREGISTERED / 400 INVALID_ARGUMENT on the token: the app was removed or the token rotated.
  if (res.status === 404 || (res.status === 400 && /registration token|UNREGISTERED|INVALID_ARGUMENT/.test(text))) {
    return { result: "invalid_token", error: text.slice(0, 200) };
  }
  return { result: "error", error: `${res.status} ${text.slice(0, 200)}` };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json(405, { error: "method_not_allowed" });

  const secret = Deno.env.get("PUSH_WEBHOOK_SECRET") ?? "";
  const given = req.headers.get("x-qnow-secret") ?? "";
  if (!secret || !timingSafeEqual(given, secret)) return json(401, { error: "unauthorized" });

  let notificationId: number;
  try {
    const body = await req.json();
    notificationId = Number(body?.notification_id);
    if (!Number.isInteger(notificationId) || notificationId <= 0) throw new Error();
  } catch {
    return json(400, { error: "notification_id required" });
  }

  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
    auth: { persistSession: false },
  });

  const record = async (status: "sent" | "failed" | "skipped", error: string | null) => {
    await supabase.from("notifications").update({ push_status: status, push_error: error }).eq("id", notificationId);
  };

  const { data: n, error: nErr } = await supabase
    .from("notifications")
    .select("id, user_id, kind, title, body, data, push_status")
    .eq("id", notificationId)
    .maybeSingle();
  if (nErr) return json(500, { error: nErr.message });
  if (!n) return json(404, { error: "notification_not_found" });
  if (n.push_status !== "pending") return json(200, { skipped: "already_processed" });

  const rawSa = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!rawSa) {
    await record("skipped", "FCM_SERVICE_ACCOUNT secret missing");
    return json(200, { skipped: "fcm_not_configured" });
  }

  let sa: ServiceAccount;
  try {
    sa = JSON.parse(rawSa);
    if (!sa.project_id || !sa.client_email || !sa.private_key) throw new Error("incomplete service account");
  } catch (e) {
    await record("failed", `bad FCM_SERVICE_ACCOUNT: ${(e as Error).message}`);
    return json(500, { error: "bad_service_account" });
  }

  const { data: tokens, error: tErr } = await supabase
    .from("device_tokens")
    .select("token")
    .eq("user_id", n.user_id);
  if (tErr) return json(500, { error: tErr.message });
  if (!tokens?.length) {
    await record("skipped", "no registered device");
    return json(200, { skipped: "no_devices" });
  }

  try {
    const accessToken = await getAccessToken(sa);
    const results = await Promise.all(tokens.map((t) => sendToToken(sa, accessToken, t.token, n)));

    const invalid = tokens.filter((_, i) => results[i].result === "invalid_token").map((t) => t.token);
    if (invalid.length) await supabase.from("device_tokens").delete().in("token", invalid);

    const sent = results.filter((r) => r.result === "sent").length;
    const firstError = results.find((r) => r.result !== "sent")?.error ?? null;
    await record(sent > 0 ? "sent" : "failed", sent > 0 ? null : firstError);
    return json(200, { sent, failed: results.length - sent, removed_tokens: invalid.length });
  } catch (e) {
    await record("failed", (e as Error).message.slice(0, 300));
    return json(502, { error: (e as Error).message });
  }
});
