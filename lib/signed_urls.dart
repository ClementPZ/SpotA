import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart';

// Signed URLs for the private spots bucket, kept while they are valid.
//
// A signed URL carries a fresh token every time it is asked for, and the
// image cache is keyed by URL. Signing again on every load handed every photo
// a new URL, so each refresh downloaded and decoded the whole crew again.
// Reusing the URL while it still has time left lets the cache hit.

// How long a URL is signed for, in seconds.
const int _lifetime = 3600;
// A URL with less than this left is signed again, so none expires on screen.
const Duration _margin = Duration(minutes: 10);

final Map<String, ({String url, DateTime expires})> _cache = {};

// The signed URL for each path that resolves. A path that fails is missing
// from the map, as with createSignedUrlsResult. Only the paths not already
// held go to the network, in one call.
Future<Map<String, String>> signedUrls(List<String> paths) async {
  final now = DateTime.now();
  final missing = {
    for (final p in paths)
      if (!(_cache[p]?.expires.isAfter(now.add(_margin)) ?? false)) p,
  }.toList();
  if (missing.isNotEmpty) {
    final signed = await supabase.storage
        .from('spots')
        .createSignedUrlsResult(missing, _lifetime);
    final expires = now.add(const Duration(seconds: _lifetime));
    for (final s in signed.whereType<SignedUrlSuccess>()) {
      _cache[s.path] = (url: s.signedUrl, expires: expires);
    }
  }
  return {
    for (final p in paths)
      if (_cache[p] != null) p: _cache[p]!.url,
  };
}
