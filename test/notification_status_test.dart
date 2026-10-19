import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spota/notifications.dart';

// Where the notification permission stands, as iOS reports it through the
// native `authStatus` call (AppDelegate.swift). "Never asked" and "refused"
// have to come out different: the first can still show the system dialog, the
// second only leads to Settings.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.spota/push');

  void answer(String? status) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'authStatus') return status;
      return null;
    });
  }

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('never asked can still show the system dialog', () async {
    answer('notDetermined');
    expect(await notificationStatus(), NotifStatus.notAsked);
  });

  test('refused can only lead to Settings', () async {
    answer('denied');
    expect(await notificationStatus(), NotifStatus.denied);
  });

  test('allowed, quietly or not, is on', () async {
    for (final granted in ['authorized', 'provisional', 'ephemeral']) {
      answer(granted);
      expect(await notificationStatus(), NotifStatus.on, reason: granted);
    }
  });
}
