// notify, 13 Oct 2026. The one server side sender of Spot a, replacing
// notify-friends ("X spotted it"), which is gone: it was not in the plan and it
// ate the daily budget.
//
// What a player can receive from here, three kinds, at most three pushes a day
// counting the local 7:15 dare, so at most two from here:
//   digest   19:00 local. "3 new spots for you", or, with nothing new and the
//            day's dare still open, a nudge. Skipped when there is nothing to
//            say. Once a day.
//   slay     somebody swept the slay on my spot.
//   comment  somebody commented on my spot.
// slay and comment share ONE slot a day: the second one is dropped, the digest
// carries the news. A plain reaction never notifies. Nothing here says WHAT is
// on a photo, nobody sees a spot before posting their own.
//
// Callers, all sending the x-webhook-secret header (PUSH_WEBHOOK_SECRET):
//   Database Webhook on public.reactions, INSERT and UPDATE
//   Database Webhook on public.comments, INSERT
//   Cron, every hour on the hour, POST {"type":"digest"}
// Deploy with --no-verify-jwt, the secret is the check.

import { createClient } from "npm:@supabase/supabase-js@2";
import { lastRefusal, send } from "../_shared/apns.ts";

const SLAY = "💅🏼";
const DIGEST_HOUR = 19;
// One event push (slay or comment) per rolling day.
const EVENT_CAP = 1;
const DAY_MS = 24 * 3600 * 1000;

type Lang = "en" | "fr" | "es";
type Copy = { title: string; body: string };

const COPY = {
  digest: {
    en: (n: number): Copy => ({
      title: "Spot a",
      body: n === 1 ? "1 new spot for you" : `${n} new spots for you`,
    }),
    fr: (n: number): Copy => ({
      title: "Spot a",
      body: n === 1 ? "1 nouveau spot pour toi" : `${n} nouveaux spots pour toi`,
    }),
    es: (n: number): Copy => ({
      title: "Spot a",
      body: n === 1 ? "1 spot nuevo para ti" : `${n} spots nuevos para ti`,
    }),
  },
  open: {
    en: { title: "Spot a", body: "Today's dare is still open." },
    fr: { title: "Spot a", body: "Le défi du jour t'attend encore." },
    es: { title: "Spot a", body: "El reto de hoy sigue abierto." },
  },
  slay: {
    en: (n: string): Copy => ({ title: "You slayed 💅🏼", body: `${n} slayed your spot` }),
    fr: (n: string): Copy => ({ title: "Tu as slayé 💅🏼", body: `${n} a slayé ton spot` }),
    es: (n: string): Copy => ({ title: "Has slayeado 💅🏼", body: `${n} ha slayeado tu spot` }),
  },
  comment: {
    en: (n: string): Copy => ({ title: "Spot a", body: `${n} commented on your spot` }),
    fr: (n: string): Copy => ({ title: "Spot a", body: `${n} a commenté ton spot` }),
    es: (n: string): Copy => ({ title: "Spot a", body: `${n} ha comentado tu spot` }),
  },
};

const lang = (l: string): Lang => (l === "fr" || l === "es" ? l : "en");

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

// Why the last pushes did not go, one line per phone.
let lastWhy: string[] = [];

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

type Token = { token: string; player_id: string; locale: string; tz: string };

// The local hour in a zone. A zone the runtime does not know falls back to UTC
// rather than failing the whole run.
function localHour(tz: string, now: Date): number {
  try {
    const h = new Intl.DateTimeFormat("en-GB", {
      timeZone: tz,
      hour: "numeric",
      hour12: false,
    }).format(now);
    return Number(h) % 24;
  } catch (_) {
    return now.getUTCHours();
  }
}

// Sends one copy per token of a player, drops dead tokens, logs one row if
// anything went out. Returns how many phones got it.
async function push(
  tokens: Token[],
  kind: "digest" | "slay" | "comment",
  copy: (t: Token) => Copy,
): Promise<number> {
  let sent = 0;
  const dead: string[] = [];
  lastWhy = [];
  for (const t of tokens) {
    const c = copy(t);
    const outcome = await send(t.token, {
      aps: { alert: { title: c.title, body: c.body }, sound: "default" },
    });
    if (outcome === "sent") sent++;
    if (outcome === "dead") dead.push(t.token);
    // Said back to the caller too, so a refusal can be read without the logs.
    if (outcome !== "sent") lastWhy.push(`${outcome}: ${lastRefusal}`);
  }
  if (dead.length) await admin.from("device_tokens").delete().in("token", dead);
  if (sent > 0) await admin.from("push_log").insert({ player_id: tokens[0].player_id, kind });
  return sent;
}

async function digest(): Promise<Response> {
  const now = new Date();
  const { data: all, error } = await admin
    .from("device_tokens")
    .select("token, player_id, locale, tz");
  if (error) return json({ error: "token lookup failed" }, 500);

  // Phones where it is 19:00 right now, grouped by player.
  const byPlayer = new Map<string, Token[]>();
  for (const t of (all ?? []) as Token[]) {
    if (localHour(t.tz, now) !== DIGEST_HOUR) continue;
    byPlayer.set(t.player_id, [...(byPlayer.get(t.player_id) ?? []), t]);
  }
  if (byPlayer.size === 0) return json({ players: 0, sent: 0 });
  let ids = [...byPlayer.keys()];

  // Once a day: the cron runs hourly, a retry must not double it.
  const recent = new Date(now.getTime() - 20 * 3600 * 1000).toISOString();
  const { data: done } = await admin
    .from("push_log")
    .select("player_id")
    .eq("kind", "digest")
    .gte("sent_at", recent)
    .in("player_id", ids);
  const doneIds = new Set((done ?? []).map((r) => r.player_id));
  ids = ids.filter((id) => !doneIds.has(id));
  if (ids.length === 0) return json({ players: 0, sent: 0 });

  const since = new Date(now.getTime() - DAY_MS).toISOString();
  const { data: counts, error: countError } = await admin.rpc("new_spots_for", {
    p_players: ids,
    p_since: since,
  });
  if (countError) return json({ error: "count failed" }, 500);
  const news = new Map<string, number>(
    (counts ?? []).map((r: { player_id: string; n: number }) => [r.player_id, r.n]),
  );

  // Who already answered today's dare: a dare spot since local midnight, which
  // at 19:00 is the last 19 hours.
  const dayStart = new Date(now.getTime() - DIGEST_HOUR * 3600 * 1000).toISOString();
  const { data: posted } = await admin
    .from("spots")
    .select("player_id")
    .in("player_id", ids)
    .not("prompt_id", "is", null)
    .eq("archived", false)
    .gte("created_at", dayStart);
  const spotted = new Set((posted ?? []).map((r) => r.player_id));

  let sent = 0;
  for (const id of ids) {
    const tokens = byPlayer.get(id)!;
    const n = news.get(id) ?? 0;
    if (n > 0) {
      sent += await push(tokens, "digest", (t) => COPY.digest[lang(t.locale)](n));
    } else if (!spotted.has(id)) {
      sent += await push(tokens, "digest", (t) => COPY.open[lang(t.locale)]);
    }
  }
  return json({ players: ids.length, sent });
}

// A slay or a comment on somebody's spot. `actorId` did it to `spotId`.
async function event(
  kind: "slay" | "comment",
  spotId: string,
  actorId: string,
): Promise<Response> {
  const { data: spot } = await admin
    .from("spots")
    .select("player_id")
    .eq("id", spotId)
    .maybeSingle();
  if (!spot) return json({ skipped: "no spot" });
  const ownerId = spot.player_id as string;
  if (ownerId === actorId) return json({ skipped: "own spot" });

  const { data: blocked } = await admin
    .from("blocks")
    .select("blocker_id")
    .or(
      `and(blocker_id.eq.${ownerId},blocked_id.eq.${actorId}),and(blocker_id.eq.${actorId},blocked_id.eq.${ownerId})`,
    )
    .limit(1);
  if (blocked && blocked.length) return json({ skipped: "blocked" });

  // The slot: one event push a rolling day.
  const since = new Date(Date.now() - DAY_MS).toISOString();
  const { count } = await admin
    .from("push_log")
    .select("id", { count: "exact", head: true })
    .eq("player_id", ownerId)
    .in("kind", ["slay", "comment"])
    .gte("sent_at", since);
  if ((count ?? 0) >= EVENT_CAP) return json({ skipped: "cap" });

  const { data: actor } = await admin
    .from("players")
    .select("display_name")
    .eq("id", actorId)
    .maybeSingle();
  if (!actor) return json({ skipped: "no actor" });
  const { data: tokens } = await admin
    .from("device_tokens")
    .select("token, player_id, locale, tz")
    .eq("player_id", ownerId);
  if (!tokens || tokens.length === 0) return json({ skipped: "no phone" });

  const name = actor.display_name as string;
  const sent = await push(
    tokens as Token[],
    kind,
    (t) => COPY[kind][lang(t.locale)](name),
  );
  return json({ sent, why: lastWhy });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);
  if (req.headers.get("x-webhook-secret") !== Deno.env.get("PUSH_WEBHOOK_SECRET")) {
    return json({ error: "unauthorized" }, 401);
  }
  const body = await req.json();

  if (body?.type === "digest") return await digest();

  const record = body?.record;
  if (body?.table === "comments" && body?.type === "INSERT" && record?.spot_id) {
    return await event("comment", record.spot_id, record.author_id);
  }
  if (body?.table === "reactions" && (body?.type === "INSERT" || body?.type === "UPDATE")) {
    // Only the slay sweep, and only the moment it turns on.
    if (record?.emoji !== SLAY || record?.swept !== true) return json({ skipped: "not a slay" });
    if (body.type === "UPDATE" && body?.old_record?.swept === true) {
      return json({ skipped: "already swept" });
    }
    return await event("slay", record.spot_id, record.voter_id);
  }
  return json({ skipped: "nothing to do" });
});
