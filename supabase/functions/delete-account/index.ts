// delete-account, V2 block B session B5, 11 Oct 2026.
//
// Deletes the caller's account and everything that hangs off it. It is a
// function and not a SQL routine for one reason: the files. Rows in
// storage.objects can be dropped from SQL, but the bytes live in object storage
// and only the Storage API removes those. HANDOFF.md already records the
// failure of doing it the other way round, two orphaned files left in the
// `spots` bucket after a cascade.
//
// Order matters. The files go first, while the spots rows still say where they
// are. Then the auth user, whose deletion cascades through players to the
// spots, reactions, comments, friendships, blocks and reports rows (reports
// keep the spot they point at only as a null). If the files fail, the account
// is left whole and the caller can try again, which is the safe way to fail.
//
// Deploy with --no-verify-jwt: the platform check of the JWT predates the new
// signing keys, so the function checks the caller itself with auth.getUser and
// acts on that id alone, never on anything the request body says.

import { createClient } from "npm:@supabase/supabase-js@2";

const BUCKET = "spots";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

// Every file under a folder, recursively. The list call is one level deep and
// returns a folder as an entry with no id.
async function listAll(
  // deno-lint-ignore no-explicit-any
  storage: any,
  prefix: string,
): Promise<string[]> {
  const found: string[] = [];
  let offset = 0;
  while (true) {
    const { data, error } = await storage.from(BUCKET).list(prefix, {
      limit: 100,
      offset,
    });
    if (error) throw error;
    for (const entry of data ?? []) {
      const full = `${prefix}/${entry.name}`;
      if (entry.id === null) found.push(...await listAll(storage, full));
      else found.push(full);
    }
    if ((data ?? []).length < 100) return found;
    offset += 100;
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "method not allowed" }, 405);

  const jwt = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!jwt) return json({ error: "unauthorized" }, 401);

  const url = Deno.env.get("SUPABASE_URL")!;
  const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  const asCaller = createClient(url, anon, {
    global: { headers: { Authorization: `Bearer ${jwt}` } },
  });
  const { data: who, error: whoError } = await asCaller.auth.getUser(jwt);
  if (whoError || !who.user) return json({ error: "unauthorized" }, 401);
  const uid = who.user.id;

  const admin = createClient(url, service);

  try {
    // 1. Every file this player owns: the paths their spots rows name, which
    //    covers the closed test's crew folders, plus anything under their own
    //    folder, which covers uploads whose row was never written.
    const paths = new Set<string>();
    const { data: spots, error: spotsError } = await admin
      .from("spots")
      .select("photo_url, selfie_url")
      .eq("player_id", uid);
    if (spotsError) throw spotsError;
    for (const s of spots ?? []) {
      if (s.photo_url) paths.add(s.photo_url);
      if (s.selfie_url) paths.add(s.selfie_url);
    }
    for (const p of await listAll(admin.storage, uid)) paths.add(p);

    const all = [...paths];
    for (let i = 0; i < all.length; i += 100) {
      const { error } = await admin.storage.from(BUCKET).remove(
        all.slice(i, i + 100),
      );
      if (error) throw error;
    }

    // 2. The account. This cascades through players to every row.
    const { error: deleteError } = await admin.auth.admin.deleteUser(uid);
    if (deleteError) throw deleteError;

    return json({ deleted: true, files: all.length });
  } catch (e) {
    console.error("delete-account failed", e);
    return json({ error: "delete failed" }, 500);
  }
});
