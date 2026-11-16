import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:spota/member_spot.dart';
import 'package:spota/photo.dart';

// What bakePhoto is for: the upload has to stay small. These tests measure it
// rather than trust it, because the cost of a spot is paid once on upload and
// again on every crew member's download.

// A stand-in for a camera frame at iPhone sensor resolution. Noise rather
// than flat colour, otherwise the JPEG compresses to almost nothing and the
// size assertions would prove nothing.
img.Image _noisyImage(int width, int height) {
  final im = img.Image(width: width, height: height);
  var seed = 7;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      im.setPixelRgb(x, y, seed % 256, (seed >> 8) % 256, (seed >> 16) % 256);
    }
  }
  return im;
}

void main() {
  test('a portrait shot is capped on its long edge, ratio kept', () {
    final source = img.encodeJpg(_noisyImage(3024, 4032), quality: 95);
    final baked = img.decodeImage(bakePhoto(source))!;

    expect(baked.height, kMaxUploadEdge);
    expect(baked.width, 1080); // 3024 / 4032 * 1440
  });

  test('a landscape shot is capped on its width', () {
    final source = img.encodeJpg(_noisyImage(4032, 3024), quality: 95);
    final baked = img.decodeImage(bakePhoto(source))!;

    expect(baked.width, kMaxUploadEdge);
    expect(baked.height, 1080);
  });

  test('a shot already under the cap is left at its size', () {
    final source = img.encodeJpg(_noisyImage(1080, 1440), quality: 95);
    final baked = img.decodeImage(bakePhoto(source))!;

    expect(baked.width, 1080);
    expect(baked.height, 1440);
  });

  test('the upload is a fraction of the sensor-resolution bytes', () {
    final source = img.encodeJpg(_noisyImage(3024, 4032), quality: 95);
    final baked = bakePhoto(source);

    // The real gain on camera photos is 5 to 10x. Noise is the worst case for
    // JPEG, so the bar here is deliberately low: anything above 3x means the
    // resize is happening.
    expect(baked.length * 3, lessThan(source.length));
  });

  test('undecodable bytes are handed back untouched, never dropped', () {
    final garbage = img.encodeJpg(img.Image(width: 1, height: 1));
    final notAnImage = garbage.sublist(0, 4);

    expect(bakePhoto(notAnImage), notAnImage);
  });

  // The selfie mirror. A flat image with one bright corner says which way
  // round the result is, where noise could not.
  test('a selfie is flipped left to right', () {
    final im = img.Image(width: 40, height: 20);
    img.fill(im, color: img.ColorRgb8(0, 0, 0));
    im.setPixelRgb(0, 0, 255, 255, 255); // top LEFT

    final mirrored = img.decodeImage(mirrorPhoto(img.encodeJpg(im)))!;

    expect(mirrored.width, 40);
    expect(mirrored.height, 20);
    // The bright pixel is now top right, and nothing is left on the left.
    expect(mirrored.getPixel(39, 0).r, greaterThan(128));
    expect(mirrored.getPixel(0, 0).r, lessThan(128));
  });

  // Same contract as bakePhoto: a capture is never lost to a decode failure.
  test('bytes that are not an image travel through the mirror untouched', () {
    final notAnImage = img.encodeJpg(img.Image(width: 1, height: 1))
        .sublist(0, 4);

    expect(mirrorPhoto(notAnImage), notAnImage);
  });

  test('the small copies are capped, and far lighter than the upload', () {
    final baked = bakePhoto(img.encodeJpg(_noisyImage(1080, 1440), quality: 95));
    final thumb = bakeThumb(baked)!;
    final teaser = bakeTeaser(baked)!;

    final thumbImage = img.decodeImage(thumb)!;
    expect(thumbImage.height, kThumbEdge);
    expect(thumbImage.width, 450); // 1080 / 1440 * 600
    expect(thumb.length, lessThan(baked.length ~/ 3));

    final teaserImage = img.decodeImage(teaser)!;
    expect(teaserImage.height, kTeaserEdge);
    expect(teaserImage.width, 24);
    expect(teaser.length, lessThan(4000));
  });

  test('a photo already smaller than a small copy is not blown up', () {
    final small = img.encodeJpg(_noisyImage(300, 400), quality: 90);
    final thumb = img.decodeImage(bakeThumb(small)!)!;
    expect(thumb.width, 300);
    expect(thumb.height, 400);
  });

  test('bytes that are not an image give no small copy', () {
    final junk = Uint8List.fromList(List<int>.generate(64, (i) => i));
    expect(bakeThumb(junk), isNull);
    expect(bakeTeaser(junk), isNull);
  });

  test('a small copy sits beside its photo in the bucket', () {
    expect(thumbPathOf('u/p/u_spot.jpg'), 'u/p/u_spot_thumb.jpg');
    expect(thumbPathOf('u/p/u_selfie.jpg'), 'u/p/u_selfie_thumb.jpg');
  });
}
