// Supabase config, SpotA.
// The publishable key is safe client-side, it ships inside the app binary.
// Never put the service_role key or the DB password here.

const String supabaseUrl = 'https://drirmimfzehlmsgeryys.supabase.co';
const String supabasePublishableKey =
    'sb_publishable_QvyRspSOsRZWpYSGI-U5Zw_8Nz-W9HP';

// Demo: Clement's crew is seeded (supabase/seed/seed_crew.sql). The landing
// screen offers to join it in one tap with no code to type, standing in for
// arriving from Clement's invite link. Both values must stay in sync with
// the seed.
const String demoCrewName = "Clément's crew";
const String demoCrewInviteCode = 'C7B9C6';

// Peer validation: how many votes a spot needs before the community counts
// it as validated. Set to 1 to start, since a small crew has to be able to
// reach it, and raised by hand once there are more players.
const int kValidationThreshold = 1;
