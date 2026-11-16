import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../theme.dart';

// A photo of the private bucket, kept on the phone once downloaded.
//
// The bucket is read through signed URLs, and a signed URL changes every hour
// (signed_urls.dart), so a cache keyed on the URL never hits twice. The key is
// the file's PATH in the bucket, which never changes: a photo is downloaded
// once and read from the phone afterwards, a cold start included. A path is
// written once and never rewritten, so a kept file cannot go stale.
//
// What is kept sits in the app's own cache folder. clearPhotoCache empties it
// when the phone stops being this player's (sign out, account deleted) and
// when somebody leaves their team (removed, blocked).
class SpotImage extends StatelessWidget {
  const SpotImage({
    super.key,
    required this.url,
    required this.path,
    this.cacheWidth,
    this.gapless = false,
  });

  final String url;
  // The file's path in the bucket, the cache key.
  final String path;
  // Decode at this width in pixels rather than at the file's own.
  final int? cacheWidth;
  // Keep the photo on screen while the next one loads, for a swap.
  final bool gapless;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      cacheKey: path,
      memCacheWidth: cacheWidth,
      fit: BoxFit.cover,
      fadeInDuration: Duration.zero,
      fadeOutDuration: Duration.zero,
      useOldImageOnUrlChange: gapless,
      errorWidget: (_, _, _) =>
          const ColoredBox(color: SpotColors.surfaceDark),
    );
  }
}

// Best effort: a cache that could not be emptied must never hold up a sign
// out or a block.
Future<void> clearPhotoCache() async {
  try {
    await DefaultCacheManager().emptyCache();
  } catch (e) {
    debugPrint('[photos] emptying the cache failed: $e');
  }
}
