import 'dart:typed_data';

import 'package:image/image.dart' as img;

// What every captured photo goes through before it is uploaded. It lives
// outside capture.dart so it can be measured under test, the cost of a spot
// being paid once on upload and then again on every crew member's download.

// Longest edge of an uploaded photo. The camera hands back the sensor's
// native resolution, several megabytes per shot. 1440 still covers a
// full-screen display on every phone we target, so nothing looks softer.
const int kMaxUploadEdge = 1440;

// JPEG quality for uploads. 88 is the point where the next step down starts
// showing on flat surfaces like a sky or a wall.
const int kUploadJpegQuality = 88;

// JPEG quality for the mirror pass. Higher than the upload on purpose: this
// encode is an intermediate one, bakePhoto re-encodes at 88 on the way out,
// and two lossy passes at the same quality show where one does not.
const int kMirrorJpegQuality = 95;

// Apply the EXIF orientation, downscale, and re-encode. Called through
// compute() from the capture screen, because a JPEG decode and encode at
// sensor resolution is heavy enough to drop frames on the main isolate.
//
// There is no composite: target and selfie stay two distinct images, since
// the member page swaps them, and the inset is drawn Flutter-side at display
// time.
Uint8List bakePhoto(Uint8List bytes) {
  // Undecodable bytes are uploaded untouched rather than lost. A spot that
  // looks wrong beats a spot that never arrives.
  // decodeImage does not only return null on bad input, it can THROW: it
  // sniffs the format by handing the bytes to each decoder in turn, and a
  // truncated file makes one of them read past the end (RangeError out of the
  // PSD sniffer, see test/photo_test.dart). Without this catch the exception
  // would surface as "Could not share your spot" and lose the capture.
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    return bytes;
  }
  if (decoded == null) return bytes;
  // Orientation first, so the cap applies to the edges as they are displayed.
  var image = img.bakeOrientation(decoded);
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > kMaxUploadEdge) {
    // Only the long edge is passed, the package keeps the aspect ratio.
    image = image.width >= image.height
        ? img.copyResize(image, width: kMaxUploadEdge)
        : img.copyResize(image, height: kMaxUploadEdge);
  }
  return img.encodeJpg(image, quality: kUploadJpegQuality);
}

// The small copy the team page cards read instead of the full upload: a card
// is about 200 points tall, 600 pixels on the densest phone we target.
const int kThumbEdge = 600;
const int kThumbJpegQuality = 80;

// The teaser, a few pixels wide: what Today draws blurred behind a padlock
// before the player has posted. It is the only file of a spot a friend can
// read with the gate shut (20261116110000_feed_gate.sql), so it carries
// colours and no content.
const int kTeaserEdge = 32;
const int kTeaserJpegQuality = 60;

// A smaller JPEG of bytes bakePhoto already turned and capped, null when they
// cannot be decoded: the small copies are extras, a spot posts without them.
Uint8List? _shrink(Uint8List baked, int edge, int quality) {
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(baked);
  } catch (_) {
    return null;
  }
  if (decoded == null) return null;
  var image = decoded;
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > edge) {
    image = image.width >= image.height
        ? img.copyResize(image, width: edge)
        : img.copyResize(image, height: edge);
  }
  return img.encodeJpg(image, quality: quality);
}

// Both called through compute(), like bakePhoto.
Uint8List? bakeThumb(Uint8List baked) =>
    _shrink(baked, kThumbEdge, kThumbJpegQuality);

Uint8List? bakeTeaser(Uint8List baked) =>
    _shrink(baked, kTeaserEdge, kTeaserJpegQuality);

// Flip a selfie left to right, at capture time.
//
// The front camera preview is mirrored by the platform and the file it hands
// back is not, so the player reviews a face they recognise and posts a
// stranger. This runs at capture rather than at upload for that reason: the
// photo that leaves the phone has to be the one that was validated.
//
// Orientation is baked FIRST. Until the EXIF rotation has been applied the
// horizontal axis is not the one the player sees, and bakeOrientation clears
// the tag on its way out, so the bakePhoto that runs at upload finds nothing
// left to apply.
//
// Any text in the background reads backwards afterwards. That is the accepted
// price of the mirror, V2.md arbitration 3.
//
// Called through compute() for the same reason as bakePhoto: a decode and an
// encode at sensor resolution drop frames on the main isolate.
Uint8List mirrorPhoto(Uint8List bytes) {
  // Same contract as bakePhoto, and the same reason: undecodable bytes travel
  // untouched rather than being lost, and decodeImage throws as well as
  // returning null.
  final img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    return bytes;
  }
  if (decoded == null) return bytes;
  final mirrored = img.flipHorizontal(img.bakeOrientation(decoded));
  // No resize here. The cap belongs to bakePhoto, which still runs on these
  // bytes at upload, and doing it twice would resample the image twice.
  return img.encodeJpg(mirrored, quality: kMirrorJpegQuality);
}
