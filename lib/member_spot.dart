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
    this.comments = const [],
  });

  final String id;
  final String playerId;
  final String displayName;
  final String spotUrl;
  final String spotPath; // bucket path, required to delete
  final String? selfieUrl; // absent when the player skipped the selfie
  final String? selfiePath;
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
  // The crew's thread on this spot, oldest first.
  final List<MemberComment> comments;

  // Only one frame is possible, and the trophy outranks the speed record.
  // Both badges still show, see SpotTile.
  SpotDistinction get distinction => isTopSpot
      ? SpotDistinction.topSpot
      : (isFirstSpot ? SpotDistinction.firstSpot : SpotDistinction.none);
}
