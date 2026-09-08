// Supabase config, SpotA.
// The publishable key is safe client-side, it ships inside the app binary.
// Never put the service_role key or the DB password here.

const String supabaseUrl = 'https://drirmimfzehlmsgeryys.supabase.co';
const String supabasePublishableKey =
    'sb_publishable_QvyRspSOsRZWpYSGI-U5Zw_8Nz-W9HP';

// Free spots a player gets each day, outside the daily dare. The cap is
// the point: the dare is the game and the free spot is the bonus, so an
// uncapped one turns the crew page into a camera roll. One rather than two,
// reverted 21 Aug: a second bonus was enough to answer a mate and never
// touch the dare, which is the one thing the day is supposed to be about.
const int kFreeSpotsPerDay = 1;

// Favourites are off for the closed test. The album, the heart on a tile
// and the heart on the member rail all disappear behind this one flag. The
// screen, the table and the RLS policies are untouched, so flipping it back
// to true is the whole job of bringing the feature back.
const bool kFavoritesEnabled = false;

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

// Peer validation: how many votes a spot needs before the community counts
// it as validated. One since 8 Sep 2026, down from two. Two was calibrated for
// about 10 players at half participation, which leaves 4 possible voters per
// spot. The first test drew 4 to 5 players, so half participation leaves two,
// and asking for two votes asked for unanimity: the mechanic was switched off
// without anything saying so. Raised by hand once there are more players.
const int kValidationThreshold = 1;
