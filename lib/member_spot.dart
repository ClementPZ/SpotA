import 'config.dart';
import 'l10n/app_localizations.dart';
import 'prompt_text.dart';
import 'theme.dart';

// One comment on a spot. A player can leave as many as they like since the
// comments_unlimited migration of 9 Oct 2026, so the list can hold several
// entries with the same authorId. displayName travels with it because a
// comment can be left by anyone in the crew, not just the spot's own owner.
class MemberComment {
  const MemberComment({
    this.id,
    required this.authorId,
    required this.displayName,
    required this.text,
    this.createdAt,
    this.reactions = const {},
  });

  // One row of the comments embed, as the crew page and the Favourites
  // album both select it.
  factory MemberComment.fromRow(Map row, {required String fallbackName}) {
    final created = row['created_at'] as String?;
    return MemberComment(
      id: row['id'] as String?,
      authorId: row['author_id'] as String,
      displayName:
          (row['players'] as Map?)?['display_name'] as String? ?? fallbackName,
      text: row['text'] as String,
      createdAt: created == null ? null : DateTime.tryParse(created)?.toLocal(),
      reactions: {
        for (final r in (row['comment_reactions'] as List? ?? const []))
          (r as Map)['voter_id'] as String: r['emoji'] as String,
      },
    );
  }

  // The embed comes back in no promised order, a thread reads oldest first.
  static List<MemberComment> listFrom(
    List? rows, {
    required String fallbackName,
  }) {
    final comments = [
      for (final row in rows ?? const [])
        MemberComment.fromRow(row as Map, fallbackName: fallbackName),
    ];
    comments.sort((a, b) {
      final ta = a.createdAt, tb = b.createdAt;
      if (ta == null || tb == null) return 0;
      return ta.compareTo(tb);
    });
    return comments;
  }

  // Null on a comment I just posted, until the insert hands its id back. A
  // bubble with no id can be neither edited nor deleted yet.
  final String? id;
  final String authorId;
  final String displayName;
  final String text;
  // Local time, null when the row carried none.
  final DateTime? createdAt;
  // Who reacted to this comment and with which emoji, one each, as the spot
  // was read. The spot page keeps the live copy, see _commentReactions.
  final Map<String, String> reactions;
}

// One crew spot: signed photos from the private bucket, plus what the feed
// needs (day and prompt text), what deletion needs (bucket paths), and what
// identity needs (a stable member colour keyed on playerId).
class MemberSpot {
  const MemberSpot({
    required this.id,
    required this.playerId,
    required this.displayName,
    required this.spotUrl,
    required this.spotPath,
    this.selfieUrl,
    this.selfiePath,
    this.spotThumbUrl,
    this.selfieThumbUrl,
    this.location,
    required this.promptDate,
    required this.promptText,
    this.isFree = false,
    this.isFirstSpot = false,
    this.isTopSpot = false,
    this.slayCount = 0,
    this.mySwept = const {},
    this.reactionCounts = const {},
    this.myReactions = const {},
    this.reactors = const [],
    this.comments = const [],
  });

  final String id;
  final String playerId;
  final String displayName;
  final String spotUrl;
  final String spotPath; // bucket path, required to delete
  final String? selfieUrl; // absent when the player skipped the selfie
  final String? selfiePath;
  // The small copies the cards read, null on a spot posted before they
  // existed (20261116120000_spot_thumbs.sql): the card reads the full photo.
  final String? spotThumbUrl;
  final String? selfieThumbUrl;
  final String? location;
  final String promptDate; // yyyy-MM-dd, how the feed groups by day
  final String promptText;
  final bool isFree; // free capture, outside today's prompt
  // Facts about play at community scale, rendered as stickers on the card
  // and on the spot page. A spot can hold both.
  final bool isFirstSpot; // first to spot this prompt
  final bool isTopSpot; // most people reacting on this prompt
  // How many players made the hidden slay sweep on this spot, each one adds a
  // SLAY stamp to the pile. And the emoji I made the sweep on: each counts
  // twice, so the crew total already holds the extra one.
  final int slayCount;
  final Set<String> mySwept;
  // Emoji reaction, count of DISTINCT people who dropped it on this spot.
  final Map<String, int> reactionCounts;
  // Which emoji I personally dropped here, a player can drop more than one.
  final Set<String> myReactions;
  // Who reacted and with what, me excluded, for the list the reactions pill
  // opens, Clement's call 21 Oct 2026. My own row is drawn from myReactions,
  // which moves as I react.
  final List<SpotReactor> reactors;
  // The crew's thread on this spot, oldest first.
  final List<MemberComment> comments;

  // Only one frame is possible, and the trophy outranks the speed record.
  // Both badges still show, see SpotTile.
  SpotDistinction get distinction => isTopSpot
      ? SpotDistinction.topSpot
      : (isFirstSpot ? SpotDistinction.firstSpot : SpotDistinction.none);
}

// Where the small copy of a photo sits in the bucket, beside it:
// `..._spot.jpg` gives `..._spot_thumb.jpg`. capture.dart writes it, the
// storage policy serves it with its photo.
String thumbPathOf(String path) => path.endsWith('.jpg')
    ? '${path.substring(0, path.length - 4)}_thumb.jpg'
    : '${path}_thumb.jpg';

// The columns and embeds a spot is read with, by the crew page and by a tap on
// a notification alike. players! with the FK spelled out: favourites,
// reactions and comments all add more spots<->players join paths, and without
// it PostgREST rejects the embed (PGRST201) and the feed comes back empty.
// Same reason comments carries its own FK-qualified players embed, for the
// author's name on everyone else's bubble. The three language columns, not
// text alone: the feed labels each day with its dare, and it has to be the
// dare the reader is playing in (prompt_text.dart).
const String kSpotSelect = 'id, player_id, photo_url, selfie_url, location, '
    'created_at, '
    'prompts(date, text, text_fr, text_es), '
    'players!spots_player_id_fkey(display_name), '
    'reactions(voter_id, emoji, swept, '
    'players!reactions_voter_id_fkey(display_name)), '
    'comments(id, author_id, text, created_at, '
    'players!comments_author_id_fkey(display_name), '
    'comment_reactions(voter_id, emoji))';

// One row read with kSpotSelect, its photos already signed, as a MemberSpot.
// `uid` tells my reactions apart. The two distinctions are counted across a
// whole day, so only a caller holding the day can pass them.
MemberSpot memberSpotFromRow(
  Map<String, dynamic> r,
  Map<String, String> signed, {
  required String? uid,
  required AppLocalizations l10n,
  Set<String> firstSpotIds = const {},
  Set<String> topSpotIds = const {},
}) {
  final prompt = (r['prompts'] as Map?)?.cast<String, dynamic>();
  final created = r['created_at'] as String? ?? '';
  final reactionCounts = <String, int>{};
  final myReactions = <String>{};
  var slayCount = 0;
  final mySwept = <String>{};
  final reactorNames = <String, String>{};
  final reactorEmoji = <String, Set<String>>{};
  for (final row in (r['reactions'] as List? ?? const [])) {
    final map = row as Map;
    final emoji = map['emoji'] as String;
    final voter = map['voter_id'] as String;
    if (voter != uid) {
      reactorNames[voter] =
          (map['players'] as Map?)?['display_name'] as String? ??
              l10n.commonAMate;
      reactorEmoji.putIfAbsent(voter, () => {}).add(emoji);
    }
    // A player who made the hidden sweep counts twice, see _sweepReact.
    final swept = map['swept'] == true;
    reactionCounts[emoji] = (reactionCounts[emoji] ?? 0) + (swept ? 2 : 1);
    final mine = map['voter_id'] as String == uid;
    if (mine) {
      myReactions.add(emoji);
      if (swept) mySwept.add(emoji);
    }
    if (swept && emoji == kReactionEmoji.first) slayCount++;
  }
  final comments = MemberComment.listFrom(
    r['comments'] as List?,
    fallbackName: l10n.commonAMate,
  );
  final id = r['id'] as String;
  return MemberSpot(
    slayCount: slayCount,
    mySwept: mySwept,
    id: id,
    playerId: r['player_id'] as String,
    displayName:
        (r['players'] as Map?)?['display_name'] as String? ??
            l10n.commonAMate,
    spotUrl: signed[r['photo_url'] as String]!,
    spotPath: r['photo_url'] as String,
    selfieUrl:
        r['selfie_url'] == null ? null : signed[r['selfie_url'] as String],
    selfiePath: r['selfie_url'] as String?,
    spotThumbUrl: signed[thumbPathOf(r['photo_url'] as String)],
    selfieThumbUrl: r['selfie_url'] == null
        ? null
        : signed[thumbPathOf(r['selfie_url'] as String)],
    location: r['location'] as String?,
    // Free spot: no prompt, so it files under the day it was created.
    promptDate: (prompt?['date'] as String?) ??
        (created.length >= 10 ? created.substring(0, 10) : ''),
    // Free spot: no prompt row at all, so there is nothing to translate.
    promptText: prompt == null ? l10n.commonFreestyle : promptText(prompt),
    isFree: prompt == null,
    isFirstSpot: firstSpotIds.contains(id),
    isTopSpot: topSpotIds.contains(id),
    reactionCounts: reactionCounts,
    myReactions: myReactions,
    reactors: [
      for (final e in reactorNames.entries)
        SpotReactor(
          name: e.value,
          emoji: [
            for (final emoji in kReactionEmoji)
              if (reactorEmoji[e.key]!.contains(emoji)) emoji,
          ],
        ),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
    comments: comments,
  );
}

// One line of the reactors list: a player and the emoji they dropped, in the
// order of the reaction menu.
class SpotReactor {
  const SpotReactor({required this.name, required this.emoji});

  final String name;
  final List<String> emoji;
}
