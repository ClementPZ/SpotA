// Supabase config, SpotA.
// The publishable key is safe client-side, it ships inside the app binary.
// Never put the service_role key or the DB password here.

// Both can be overridden at build time, `--dart-define=SPOTA_SUPABASE_URL=...`
// and `SPOTA_SUPABASE_KEY=...`, which is how a build is pointed at a local
// stack (`supabase start`) to try a migration before it goes anywhere near the
// live base. Without them the live project is used.
const String supabaseUrl = String.fromEnvironment(
  'SPOTA_SUPABASE_URL',
  defaultValue: 'https://drirmimfzehlmsgeryys.supabase.co',
);
const String supabasePublishableKey = String.fromEnvironment(
  'SPOTA_SUPABASE_KEY',
  defaultValue: 'sb_publishable_QvyRspSOsRZWpYSGI-U5Zw_8Nz-W9HP',
);

// Free spots a player gets each day, outside the daily dare. The cap is
// the point: the dare is the game and the free spot is the bonus, so an
// uncapped one turns the crew page into a camera roll. One rather than two,
// reverted 21 Aug: a second bonus was enough to answer a mate and never
// touch the dare, which is the one thing the day is supposed to be about.
const int kFreeSpotsPerDay = 1;

// The free spot comes back twice a day: at local midnight, and at this hour,
// the evening notification. Spent before it, it is back at it. Spent after
// it, back at midnight. Never more than kFreeSpotsPerDay at once, the count
// is spots posted since the last of the two moments, so nothing accumulates.
const int kFreeSpotRechargeHour = 19;

// Favourites are off for the closed test. The album, the heart on a tile
// and the heart on the member rail all disappear behind this one flag. The
// screen, the table and the RLS policies are untouched, so flipping it back
// to true is the whole job of bringing the feature back.
const bool kFavoritesEnabled = false;

// The free spot button on Today is hidden, Clement's call 19 Oct 2026: it let
// a player skip the dare of the day. The crew page keeps its own. Flipping
// this back to true is the whole job, the code under it is untouched.
const bool kFreeSpotOnToday = false;

// Unlocks the crew switcher behind the long press on the crew page header.
// NOT a secret and not a credential: it masks an interface, nothing else. The
// invite codes are what actually let a device into a crew, RLS is unchanged,
// and there is no admin flag anywhere in the schema. Its whole job is to keep
// a tester from stumbling into a screen that is not for them.
//
// Two letters since 24 Aug, down from SPOTASWITCH. It is typed at arm's
// length on a phone every time the switcher is opened, and a mask that long
// only taxed the one person it was never hiding anything from.
const String kCrewSwitchUnlockCode = 'GO';

// The five reactions. Three since the emoji session of 10 Sep 2026, which
// replaced both peer validation and the best-spot upvote, plus nail polish
// and finger heart with the Mix 3 redesign, Oct 2026. The order is the arc's
// and the counters'. The list is copied by hand in the reactions_emoji_check
// constraint, the two skin tone modifiers included: a string that differs by
// one code point is refused by the database.
// Top to bottom on the arc, so bottom to top it reads finger heart, laugh,
// fire, love eyes, slay: a thumb sweeping up ends on the nails.
const List<String> kReactionEmoji = ['💅🏼', '😍', '🔥', '😂', '🫰🏼'];

// The link under "Go wake up your crew", and the fallback under a shared spot
// when the player's invite code could not be read (invite.dart shareLinkFor).
// A universal link since 17 Oct 2026, and from build 25 an app already open
// goes back to the day on it (main.dart):
// the app opens from it when it is installed, the public Spot a page shows
// otherwise. It opens the app and nothing more, a given spot is still not
// reachable from outside.
const String kShareLink = 'https://clementpz.com/spota';

// Where a friend's invite link lives, `<base>/<code>`. A universal link when
// the app is installed (clementpz.com/.well-known/apple-app-site-association),
// otherwise the page, which sends the visitor to the store.
const String kInviteLinkBase = 'https://clementpz.com/spota/join';

// The most friends one player can have, V2.md arbitration 6. The database
// enforces it in accept_invite, this copy is only for the words around it.
const int kFriendCap = 15;
