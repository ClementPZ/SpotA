// The emoji of the day, thrown in the spotted moment. One a day, the same for
// everybody on the same date, always positive or neutral: nothing that reads
// as a reproach, a loss or a threat. The list loops, so the day number picks
// the entry and a new one follows every midnight.
const List<String> kDailyEmoji = [
  '❤️', '🔥', '⭐', '🎉', '😎', '🌈', '💜', '🍀', '🚀', '🌸',
  '🍕', '⚡', '🦄', '🌞', '🎈', '🧡', '🍓', '👀', '🎯', '🌊',
  '💛', '🥳', '🍉', '🪩', '💚', '🐝', '📸', '🍒', '✨', '🧿',
  '🎶',
];

// Days since the epoch in local time, so the emoji turns over at the player's
// midnight, the same boundary the dare uses.
String emojiOfDay([DateTime? now]) {
  final d = now ?? DateTime.now();
  final days = DateTime.utc(d.year, d.month, d.day)
      .difference(DateTime.utc(1970))
      .inDays;
  return kDailyEmoji[days % kDailyEmoji.length];
}
