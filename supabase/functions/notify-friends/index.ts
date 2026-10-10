// notify-friends, V2 block B session B6, 11 Oct 2026.
//
// When somebody posts the day's dare, their friends get one notification. It is
// called by a Database Webhook on INSERT into public.spots (the dashboard sets
// that up, README "Push"), with the new row in the body.
//
// It says WHO posted and never WHAT. Nobody sees a spot before posting their own,
// so a notification that described the photo would break the one rule of the
// game. A free spot, which answers no dare, sends nothing: it would turn every
// bonus photo into a ping.
//
// APNs is spoken directly, no Firebase. A provider token (ES256, signed with the
// .p8 key) goes in the authorization header over HTTP/2. TestFlight and App
// Store builds use the production host, a build run from Xcode uses the sandbox
// one, and a token only works on its own, so a refused token is tried on the
// other before being given up on. A token APNs says is dead is deleted.
//
// Secrets, set with `supabase secrets set`: APNS_KEY_P8 (the file's text),
// APNS_KEY_ID, APNS_TEAM_ID, APNS_BUNDLE_ID, PUSH_WEBHOOK_SECRET (sent by the
// webhook in the x-webhook-secret header, so nobody else can trigger sends).

import { createClient } from "npm:@supabase/supabase-js@2";

const COPY: Record<string, (name: string) => { title: string; body: string }> = {
  en: (n) => ({ title: `${n} spotted it`, body: "Today's dare is in. Your turn." }),
  fr: (n) => ({ title: `${n} a spotté`, body: "Le défi du jour est posté. À toi." }),
  es: (n) => ({ title: `${n} ya lo ha spoteado`, body: "El reto de hoy está dentro. Te toca." }),
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

const b64url = (data: ArrayBuffer | string) => {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

// A provider token is good for an hour at most and APNs refuses one that is
// regenerated more than every 20 minutes, so it is cached for 40.
let cached: { jwt: string; at: number } | null = null;

async function providerToken(): Promise<string> {
  if (cached && Date.now() - cached.at < 40 * 60 * 1000) return cached.jwt;
  const pem = Deno.env.get("APNS_KEY_P8")!;
  const der = Uint8Array.from(
    atob(pem.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "")),
    (c) => c.charCodeAt(0),
  );
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["sign"],
  );
  const header = b64url(
    JSON.stringify({ alg: "ES256", kid: Deno.env.get("APNS_KEY_ID") }),
  );
  const claims = b64url(
    JSON.stringify({
      iss: Deno.env.get("APNS_TEAM_ID"),
      iat: Math.floor(Date.now() / 1000),
    }),
  );
  const signature = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const jwt = `${header}.${claims}.${b64url(signature)}`;
  cached = { jwt, at: Date.now() };
  return jwt;
}

type Outcome = "sent" | "dead" | "retry-other-host" | "failed";

async function sendOnce(
  host: string,
  token: string,
  payload: unknown,
): Promise<Outcome> {
  const res = await fetch(`https://${host}/3/device/${token}`, {
    method: "POST",
    headers: {
      authorization: `bearer ${await providerToken()}`,
      "apns-topic": Deno.env.get("APNS_BUNDLE_ID")!,
      "apns-push-type": "alert",
      "apns-priority": "10",
      "content-type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  if (res.status === 200) return "sent";
  let reason = "";
  try {
    reason = (await res.json()).reason ?? "";
  } catch (_) { /* no body */ }
  // BadDeviceToken is what the wrong host answers for a token that is fine on
  // the other one, so it is not proof of death on its own.
  if (reason === "BadDeviceToken") return "retry-other-host";
  if (res.status === 410 || reason === "Unregistered") return "dead";
  console.error("apns refused", res.status, reason);
  return "failed";
}

async function send(token: string, payload: unknown): Promise<Outcome> {
  const first = await sendOnce("api.push.apple.com", token, payload);
  if (first !== "retry-other-host") return first;
  const second = await sendOnce("api.sandbox.push.apple.com", token, payload);
  return second === "retry-other-host" ? "dead" : second;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);
  if (req.headers.get("x-webhook-secret") !== Deno.env.get("PUSH_WEBHOOK_SECRET")) {
    return json({ error: "unauthorized" }, 401);
  }

  const body = await req.json();
  const spot = body?.record;
  if (body?.type !== "INSERT" || !spot?.player_id) return json({ skipped: "not an insert" });
  // Free spot, nothing to announce.
  if (!spot.prompt_id) return json({ skipped: "free spot" });

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data: poster } = await admin
    .from("players")
    .select("display_name")
    .eq("id", spot.player_id)
    .maybeSingle();
  if (!poster) return json({ skipped: "no poster" });

  const { data: edges, error: edgesError } = await admin
    .from("friendships")
    .select("player_a, player_b")
    .or(`player_a.eq.${spot.player_id},player_b.eq.${spot.player_id}`);
  if (edgesError) return json({ error: "friends lookup failed" }, 500);
  const friendIds = (edges ?? []).map((e) =>
    e.player_a === spot.player_id ? e.player_b : e.player_a
  );
  if (friendIds.length === 0) return json({ sent: 0 });

  const { data: tokens, error: tokensError } = await admin
    .from("device_tokens")
    .select("token, locale")
    .in("player_id", friendIds);
  if (tokensError) return json({ error: "token lookup failed" }, 500);

  let sent = 0;
  const dead: string[] = [];
  for (const t of tokens ?? []) {
    const copy = (COPY[t.locale] ?? COPY.en)(poster.display_name);
    const outcome = await send(t.token, {
      aps: { alert: { title: copy.title, body: copy.body }, sound: "default" },
    });
    if (outcome === "sent") sent++;
    if (outcome === "dead") dead.push(t.token);
  }
  if (dead.length) await admin.from("device_tokens").delete().in("token", dead);

  return json({ sent, removed: dead.length });
});
