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
