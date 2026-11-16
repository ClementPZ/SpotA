// Taking somebody out of the crew, which is deleting the edge between two
// players. A pair is stored once with the smaller id first (the friendships
// table's ordering check), so the two ids are put in that order here. The
// delete policy lets either side do it, and nothing else may.

import 'main.dart';
import 'widgets/spot_image.dart';

Future<void> removeFriend(String otherId) async {
  final me = supabase.auth.currentUser!.id;
  final first = me.compareTo(otherId) < 0 ? me : otherId;
  final second = first == me ? otherId : me;
  await supabase
      .from('friendships')
      .delete()
      .eq('player_a', first)
      .eq('player_b', second);
  // Their photos are no longer this player's to see, the copies kept on the
  // phone go with the edge.
  await clearPhotoCache();
}
