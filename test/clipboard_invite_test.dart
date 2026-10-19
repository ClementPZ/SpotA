import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spota/pending_invite.dart';

// The two clipboard reads of pending_invite.dart, against a fake system
// clipboard: the one at the first launch (once per install) and the one behind
// "I have an invite link" (on every tap). The iOS paste prompt itself is not
// testable here, a refusal reaches the app as a clipboard with no text.

const _link = 'https://clementpz.com/spota/join/from/Alice/B3475C6F';

// Answers Clipboard.getData with [text], or fails when [text] is the string
// 'throw', counting how many times the clipboard was read.
int _reads = 0;

void _clipboardHolds(String? text) {
  _reads = 0;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method != 'Clipboard.getData') return null;
    _reads++;
    if (text == 'throw') throw PlatformException(code: 'denied');
    return text == null ? null : <String, dynamic>{'text': text};
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  group('on a tap, I have an invite link', () {
    test('keeps the code of a link copied from a chat', () async {
      _clipboardHolds(_link);
      expect(await adoptInviteFromClipboardNow(), isTrue);
      expect(await loadPendingInvite(), 'B3475C6F');
    });

    test('keeps nothing when the clipboard holds something else', () async {
      _clipboardHolds('see you at 8');
      expect(await adoptInviteFromClipboardNow(), isFalse);
      expect(await loadPendingInvite(), isNull);
    });

    test('keeps nothing when the paste was refused', () async {
      _clipboardHolds(null);
      expect(await adoptInviteFromClipboardNow(), isFalse);
      expect(await loadPendingInvite(), isNull);
    });

    test('says no, and does not crash, when the clipboard read fails', () async {
      _clipboardHolds('throw');
      expect(await adoptInviteFromClipboardNow(), isFalse);
      expect(await loadPendingInvite(), isNull);
    });

    test('reads again on every tap', () async {
      _clipboardHolds('nothing yet');
      expect(await adoptInviteFromClipboardNow(), isFalse);
      _clipboardHolds(_link);
      expect(await adoptInviteFromClipboardNow(), isTrue);
      expect(_reads, 1);
    });
  });

  group('at the first launch', () {
    test('keeps the code of the link the page left', () async {
      _clipboardHolds('https://clementpz.com/spota/join/B3475C6F');
      await adoptInviteFromClipboard();
      expect(await loadPendingInvite(), 'B3475C6F');
    });

    test('reads the clipboard once per install, however it went', () async {
      _clipboardHolds(null);
      await adoptInviteFromClipboard();
      expect(_reads, 1);

      _clipboardHolds(_link);
      await adoptInviteFromClipboard();
      expect(_reads, 0);
      expect(await loadPendingInvite(), isNull);
    });

    test('leaves other clipboard content alone', () async {
      _clipboardHolds('a recipe');
      await adoptInviteFromClipboard();
      expect(await loadPendingInvite(), isNull);
    });
  });
}
