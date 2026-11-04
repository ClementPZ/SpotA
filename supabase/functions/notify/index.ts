// notify, 13 Oct 2026, reworked 19 Oct 2026 (Push v3). The one server side
// sender of Spot a.
//
// What a player can receive from here:
//   digest    19:00 local, to a player who has not posted today's dare: a
//             nudge. Nothing for a player who posted. Once a day.
//                                                             switch dare_reminder
//   slay      somebody swept the slay on my spot. Always on, it is rare.
//   post      somebody in my crew posted today's dare.        switch crew_post
//   comment   somebody commented my spot.                     switch comment_mine
//             somebody commented a spot of my crew.           switch comment_any
//   reaction  somebody reacted to my spot.                    switch reaction_mine
//             somebody reacted to a spot of my crew.          switch reaction_any
//   comment_after    somebody commented a spot I commented.   switch comment_after
//   comment_reaction somebody reacted to my comment.          switch comment_reaction
// The switches live in notification_prefs, a missing row reads as the
// defaults (dare_reminder, crew_post and comment_mine on, the rest off).
// The two comment switches (4 Nov 2026) are held to one push an hour per
// player and per spot, like the reactions.
// dare_reminder is ONE line in the app for two notifications: this 19:00 one
// and the 11:55 the phone arms by itself. No daily cap since
// 19 Oct 2026, Clement's call: the player chose what they get. Reactions are
// held to one push an hour per player and per spot, so a burst of five emoji
// is one notification.
//
// Nothing here says WHAT is on a photo, nobody sees a spot before posting
// their own. Every push carries `spota: {route, spot_id}` so a tap opens the
// right screen (lib/notification_routes.dart), plus `kind`, `actor` and
// `emoji` since build 24, and the app keeps the gate: from build 24 every
// spot stays locked behind the dare for a player who has not posted today.
//
// "Of my crew" means a spot of a friend, told only to a player who is a friend
// of both the spot's owner and the one who acted: the app would not even show
// the name of a stranger, the push does not either.
//
// Callers, all sending the x-webhook-secret header (PUSH_WEBHOOK_SECRET):
//   Database Webhook on public.spots, INSERT
//   Database Webhook on public.reactions, INSERT and UPDATE
//   Database Webhook on public.comments, INSERT
//   Database Webhook on public.comment_reactions, INSERT
//   Cron, every hour on the hour, POST {"type":"digest"}
// Deploy with --no-verify-jwt, the secret is the check.

import { createClient } from "npm:@supabase/supabase-js@2";
import { lastRefusal, send } from "../_shared/apns.ts";

const SLAY = "💅🏼";
const DIGEST_HOUR = 19;
// One reaction push per player and per spot in this window.
const REACTION_GAP_MS = 3600 * 1000;

type Lang = "en" | "fr" | "es";
type Copy = { title: string; body: string };
type Kind =
  | "digest"
  | "slay"
  | "comment"
  | "post"
  | "reaction"
  | "comment_after"
  | "comment_reaction";
// Where a tap lands, read by the app.
type Route = "today" | "spot" | "comments";

type Prefs = {
  dare_reminder: boolean;
  crew_post: boolean;
  comment_mine: boolean;
  reaction_mine: boolean;
  comment_any: boolean;
  reaction_any: boolean;
  comment_after: boolean;
  comment_reaction: boolean;
};
const DEFAULT_PREFS: Prefs = {
  dare_reminder: true,
  crew_post: true,
  comment_mine: true,
  reaction_mine: false,
  comment_any: false,
  reaction_any: false,
  comment_after: false,
  comment_reaction: false,
};

const COPY = {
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
  post: {
    en: (n: string): Copy => ({ title: "Spot a", body: `${n} posted their spot` }),
    fr: (n: string): Copy => ({ title: "Spot a", body: `${n} a posté son spot` }),
    es: (n: string): Copy => ({ title: "Spot a", body: `${n} ha posteado su spot` }),
  },
  comment: {
    en: (n: string): Copy => ({ title: "Spot a", body: `${n} commented on your spot` }),
    fr: (n: string): Copy => ({ title: "Spot a", body: `${n} a commenté ton spot` }),
    es: (n: string): Copy => ({ title: "Spot a", body: `${n} ha comentado tu spot` }),
  },
  commentAny: {
    en: (n: string, o: string): Copy => ({ title: "Spot a", body: `${n} commented on ${o}'s spot` }),
    fr: (n: string, o: string): Copy => ({ title: "Spot a", body: `${n} a commenté le spot de ${o}` }),
    es: (n: string, o: string): Copy => ({ title: "Spot a", body: `${n} ha comentado el spot de ${o}` }),
  },
  commentAfter: {
    en: (n: string, o: string): Copy => ({ title: "Spot a", body: `${n} commented after you on ${o}'s spot` }),
    fr: (n: string, o: string): Copy => ({ title: "Spot a", body: `${n} a commenté après toi sur le spot de ${o}` }),
    es: (n: string, o: string): Copy => ({ title: "Spot a", body: `${n} ha comentado después de ti en el spot de ${o}` }),
  },
  commentReaction: {
    en: (n: string, e: string): Copy => ({ title: "Spot a", body: `${n} reacted ${e} to your comment` }),
    fr: (n: string, e: string): Copy => ({ title: "Spot a", body: `${n} a réagi ${e} à ton commentaire` }),
    es: (n: string, e: string): Copy => ({ title: "Spot a", body: `${n} ha reaccionado ${e} a tu comentario` }),
  },
  reaction: {
    en: (n: string, e: string): Copy => ({ title: "Spot a", body: `${n} reacted ${e} to your spot` }),
    fr: (n: string, e: string): Copy => ({ title: "Spot a", body: `${n} a réagi ${e} à ton spot` }),
    es: (n: string, e: string): Copy => ({ title: "Spot a", body: `${n} ha reaccionado ${e} a tu spot` }),
  },
  reactionAny: {
    en: (n: string, e: string, o: string): Copy => ({ title: "Spot a", body: `${n} reacted ${e} to ${o}'s spot` }),
    fr: (n: string, e: string, o: string): Copy => ({ title: "Spot a", body: `${n} a réagi ${e} au spot de ${o}` }),
    es: (n: string, e: string, o: string): Copy => ({ title: "Spot a", body: `${n} ha reaccionado ${e} al spot de ${o}` }),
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

// Sends one copy per token of ONE player, drops dead tokens, logs one row if
// anything went out. Returns how many phones got it.
async function push(
  tokens: Token[],
  kind: Kind,
  copy: (t: Token) => Copy,
  route: Route,
  spotId: string | null = null,
  // Who did it and with what, for the line the app shows under the dare when
  // it holds a tap back until the player posts (build 24). Older builds
  // ignore them.
  extra: { actor?: string; emoji?: string } = {},
): Promise<number> {
  let sent = 0;
  const dead: string[] = [];
  for (const t of tokens) {
    const c = copy(t);
    const outcome = await send(t.token, {
      aps: { alert: { title: c.title, body: c.body }, sound: "default" },
      spota: { route, spot_id: spotId, kind, ...extra },
    });
    if (outcome === "sent") sent++;
    if (outcome === "dead") dead.push(t.token);
    // Said back to the caller too, so a refusal can be read without the logs.
    if (outcome !== "sent") lastWhy.push(`${outcome}: ${lastRefusal}`);
  }
  if (dead.length) await admin.from("device_tokens").delete().in("token", dead);
  if (sent > 0) {
    await admin
      .from("push_log")
      .insert({ player_id: tokens[0].player_id, kind, spot_id: spotId });
  }
  return sent;
}

// The phones of these players, grouped by player.
async function tokensOf(ids: string[]): Promise<Map<string, Token[]>> {
  const out = new Map<string, Token[]>();
  if (ids.length === 0) return out;
  const { data } = await admin
    .from("device_tokens")
    .select("token, player_id, locale, tz")
    .in("player_id", ids);
  for (const t of (data ?? []) as Token[]) {
    out.set(t.player_id, [...(out.get(t.player_id) ?? []), t]);
  }
  return out;
}

// Each player's switches, the defaults for a player with no row.
async function prefsOf(ids: string[]): Promise<Map<string, Prefs>> {
  const out = new Map<string, Prefs>();
  for (const id of ids) out.set(id, DEFAULT_PREFS);
  if (ids.length === 0) return out;
  const { data } = await admin
    .from("notification_prefs")
    .select("player_id, dare_reminder, crew_post, comment_mine, reaction_mine, comment_any, reaction_any, comment_after, comment_reaction")
    .in("player_id", ids);
  for (const r of data ?? []) out.set(r.player_id as string, r as unknown as Prefs);
  return out;
}

// A player's friends.
async function friendsOf(id: string): Promise<Set<string>> {
  const { data } = await admin
    .from("friendships")
    .select("player_a, player_b")
    .or(`player_a.eq.${id},player_b.eq.${id}`);
  return new Set((data ?? []).map((r) => (r.player_a === id ? r.player_b : r.player_a) as string));
}

// Everybody a player blocked or was blocked by.
async function blockedWith(id: string): Promise<Set<string>> {
  const { data } = await admin
    .from("blocks")
    .select("blocker_id, blocked_id")
    .or(`blocker_id.eq.${id},blocked_id.eq.${id}`);
  return new Set((data ?? []).map((r) => (r.blocker_id === id ? r.blocked_id : r.blocker_id) as string));
}

async function namesOf(ids: string[]): Promise<Map<string, string>> {
  const { data } = await admin.from("players").select("id, display_name").in("id", ids);
  return new Map((data ?? []).map((r) => [r.id as string, (r.display_name as string) ?? "?"]));
}

async function ownerOf(spotId: string): Promise<string | null> {
  const { data } = await admin
    .from("spots")
    .select("player_id, archived")
    .eq("id", spotId)
    .maybeSingle();
  if (!data || data.archived) return null;
  return data.player_id as string;
}

// Whether this player already heard a push of this kind about this spot within
// the hour.
async function reactionHeld(
  playerId: string,
  spotId: string,
  kind: Kind = "reaction",
): Promise<boolean> {
  const since = new Date(Date.now() - REACTION_GAP_MS).toISOString();
  const { count } = await admin
    .from("push_log")
    .select("id", { count: "exact", head: true })
    .eq("player_id", playerId)
    .eq("spot_id", spotId)
    .eq("kind", kind)
    .gte("sent_at", since);
  return (count ?? 0) > 0;
}

// The friends of both the owner and the actor, minus the two of them and
// anybody blocked with either: who may hear about a spot that is not theirs.
async function bystanders(ownerId: string, actorId: string): Promise<string[]> {
  const [ownerFriends, actorFriends, ownerBlocks, actorBlocks] = await Promise.all([
    friendsOf(ownerId),
    friendsOf(actorId),
    blockedWith(ownerId),
    blockedWith(actorId),
  ]);
  return [...ownerFriends].filter((id) =>
    id !== actorId &&
    id !== ownerId &&
    actorFriends.has(id) &&
    !ownerBlocks.has(id) &&
    !actorBlocks.has(id)
  );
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

  // Only a player who has not posted hears from the evening, Clement's call
  // 19 Oct 2026. The "3 new spots for you" count is gone: a player who wants
  // to know when the crew posts keeps the crew post push on.
  const prefs = await prefsOf(ids.filter((id) => !spotted.has(id)));
  let sent = 0;
  for (const id of ids) {
    if (spotted.has(id)) continue;
    if (!prefs.get(id)!.dare_reminder) continue;
    sent += await push(byPlayer.get(id)!, "digest", (t) => COPY.open[lang(t.locale)], "today");
  }
  return json({ players: ids.length, sent });
}

// A spot was posted. Only an answer to the dare, free spots stay quiet,
// Clement's call 19 Oct 2026.
async function onSpot(record: Record<string, unknown>): Promise<Response> {
  if (!record?.prompt_id || record?.archived === true) return json({ skipped: "not a dare spot" });
  const posterId = record.player_id as string;
  const spotId = record.id as string;
  const [friends, blocks] = await Promise.all([friendsOf(posterId), blockedWith(posterId)]);
  const candidates = [...friends].filter((id) => !blocks.has(id));
  const prefs = await prefsOf(candidates);
  const ids = candidates.filter((id) => prefs.get(id)!.crew_post);
  if (ids.length === 0) return json({ sent: 0 });
  const [tokens, names] = await Promise.all([tokensOf(ids), namesOf([posterId])]);
  const name = names.get(posterId) ?? "?";
  let sent = 0;
  for (const id of ids) {
    const phones = tokens.get(id);
    if (!phones) continue;
    sent += await push(phones, "post", (t) => COPY.post[lang(t.locale)](name), "spot", spotId, {
      actor: name,
    });
  }
  return json({ sent, why: lastWhy });
}

// Everybody who commented this spot before, but the one who just did.
async function earlierCommenters(spotId: string, actorId: string): Promise<Set<string>> {
  const { data } = await admin
    .from("comments")
    .select("author_id")
    .eq("spot_id", spotId)
    .neq("author_id", actorId);
  return new Set((data ?? []).map((r) => r.author_id as string));
}

async function onComment(spotId: string, actorId: string): Promise<Response> {
  const ownerId = await ownerOf(spotId);
  if (!ownerId) return json({ skipped: "no spot" });
  const others = await bystanders(ownerId, actorId);
  const ownerBlocks = await blockedWith(ownerId);
  const ownerToo = ownerId !== actorId && !ownerBlocks.has(actorId);
  const prefs = await prefsOf(ownerToo ? [ownerId, ...others] : others);
  const ids = [
    ...(ownerToo && prefs.get(ownerId)!.comment_mine ? [ownerId] : []),
    ...others.filter((id) => prefs.get(id)!.comment_any),
  ];
  // Who commented here before, among those who may hear about this spot (the
  // owner is not one of them, they already have comment_mine). A player who
  // already gets every comment through comment_any is not told twice.
  const earlier = await earlierCommenters(spotId, actorId);
  const afterIds = others.filter((id) =>
    earlier.has(id) && !ids.includes(id) && prefs.get(id)!.comment_after
  );
  const everyone = [...ids, ...afterIds];
  if (everyone.length === 0) return json({ sent: 0 });
  const [tokens, names] = await Promise.all([tokensOf(everyone), namesOf([actorId, ownerId])]);
  const actor = names.get(actorId) ?? "?";
  const owner = names.get(ownerId) ?? "?";
  let sent = 0;
  for (const id of ids) {
    const phones = tokens.get(id);
    if (!phones) continue;
    sent += await push(
      phones,
      "comment",
      (t) =>
        id === ownerId
          ? COPY.comment[lang(t.locale)](actor)
          : COPY.commentAny[lang(t.locale)](actor, owner),
      "comments",
      spotId,
      { actor },
    );
  }
  for (const id of afterIds) {
    const phones = tokens.get(id);
    if (!phones || await reactionHeld(id, spotId, "comment_after")) continue;
    sent += await push(
      phones,
      "comment_after",
      (t) => COPY.commentAfter[lang(t.locale)](actor, owner),
      "comments",
      spotId,
      { actor },
    );
  }
  return json({ sent, why: lastWhy });
}

// Somebody reacted to a comment. Only the comment's author hears of it, and
// only when they switched it on: never for a reaction on their own comment,
// never from a player they are blocked with, and only from someone they are a
// friend of or the owner of the spot, the app would not show the name of a
// stranger either.
async function onCommentReaction(record: Record<string, unknown>): Promise<Response> {
  const commentId = record?.comment_id as string;
  const voterId = record?.voter_id as string;
  const emoji = record?.emoji as string;
  if (!commentId || !voterId) return json({ skipped: "no comment" });
  const { data: comment } = await admin
    .from("comments")
    .select("author_id, spot_id")
    .eq("id", commentId)
    .maybeSingle();
  if (!comment || comment.author_id === voterId) return json({ skipped: "nothing to tell" });
  const authorId = comment.author_id as string;
  const spotId = comment.spot_id as string;
  const ownerId = await ownerOf(spotId);
  if (!ownerId) return json({ skipped: "no spot" });
  const [blocks, voterFriends] = await Promise.all([blockedWith(authorId), friendsOf(voterId)]);
  if (blocks.has(voterId)) return json({ skipped: "blocked" });
  if (!voterFriends.has(authorId) && authorId !== ownerId && voterId !== ownerId) {
    return json({ skipped: "not a friend" });
  }
  const prefs = await prefsOf([authorId]);
  if (!prefs.get(authorId)!.comment_reaction) return json({ sent: 0 });
  const phones = (await tokensOf([authorId])).get(authorId);
  if (!phones || await reactionHeld(authorId, spotId, "comment_reaction")) return json({ sent: 0 });
  const actor = (await namesOf([voterId])).get(voterId) ?? "?";
  const sent = await push(
    phones,
    "comment_reaction",
    (t) => COPY.commentReaction[lang(t.locale)](actor, emoji),
    "comments",
    spotId,
    { actor, emoji },
  );
  return json({ sent, why: lastWhy });
}

// A reaction row arrived or changed. The slay sweep turning on goes to the
// owner as a slay, always. A new reaction goes to whoever switched it on.
async function onReaction(
  type: string,
  record: Record<string, unknown>,
  old: Record<string, unknown> | null,
): Promise<Response> {
  const spotId = record?.spot_id as string;
  const actorId = record?.voter_id as string;
  const emoji = record?.emoji as string;
  if (!spotId || !actorId) return json({ skipped: "no spot" });
  const slayNow = emoji === SLAY && record?.swept === true &&
    !(type === "UPDATE" && old?.swept === true);
  // An UPDATE is only ever the sweep, a plain reaction is an INSERT.
  if (type === "UPDATE" && !slayNow) return json({ skipped: "not a new sweep" });

  const ownerId = await ownerOf(spotId);
  if (!ownerId) return json({ skipped: "no spot" });
  const ownerBlocks = await blockedWith(ownerId);
  const ownerReachable = ownerId !== actorId && !ownerBlocks.has(actorId);
  const others = type === "INSERT" ? await bystanders(ownerId, actorId) : [];
  const prefs = await prefsOf(ownerReachable ? [ownerId, ...others] : others);
  const names = await namesOf([actorId, ownerId]);
  const actor = names.get(actorId) ?? "?";
  const owner = names.get(ownerId) ?? "?";

  let sent = 0;
  if (ownerReachable) {
    const phones = (await tokensOf([ownerId])).get(ownerId);
    if (phones && slayNow) {
      sent += await push(phones, "slay", (t) => COPY.slay[lang(t.locale)](actor), "spot", spotId, {
        actor,
      });
    } else if (
      phones && type === "INSERT" && prefs.get(ownerId)!.reaction_mine &&
      !(await reactionHeld(ownerId, spotId))
    ) {
      sent += await push(
        phones,
        "reaction",
        (t) => COPY.reaction[lang(t.locale)](actor, emoji),
        "spot",
        spotId,
        { actor, emoji },
      );
    }
  }
  const ids = others.filter((id) => prefs.get(id)!.reaction_any);
  const tokens = await tokensOf(ids);
  for (const id of ids) {
    const phones = tokens.get(id);
    if (!phones || await reactionHeld(id, spotId)) continue;
    sent += await push(
      phones,
      "reaction",
      (t) => COPY.reactionAny[lang(t.locale)](actor, emoji, owner),
      "spot",
      spotId,
      { actor, emoji },
    );
  }
  return json({ sent, why: lastWhy });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);
  if (req.headers.get("x-webhook-secret") !== Deno.env.get("PUSH_WEBHOOK_SECRET")) {
    return json({ error: "unauthorized" }, 401);
  }
  lastWhy = [];
  const body = await req.json();

  if (body?.type === "digest") return await digest();

  const record = body?.record;
  if (body?.table === "spots" && body?.type === "INSERT" && record?.id) {
    return await onSpot(record);
  }
  if (body?.table === "comments" && body?.type === "INSERT" && record?.spot_id) {
    return await onComment(record.spot_id, record.author_id);
  }
  if (body?.table === "comment_reactions" && body?.type === "INSERT" && record?.comment_id) {
    return await onCommentReaction(record);
  }
  if (body?.table === "reactions" && (body?.type === "INSERT" || body?.type === "UPDATE")) {
    return await onReaction(body.type, record, body?.old_record ?? null);
  }
  return json({ skipped: "nothing to do" });
});
