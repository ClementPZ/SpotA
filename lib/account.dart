// Sign in, for the accounts of V2 block B.
//
// Two ways in, Apple and an email code. Both end on the same Supabase user, so
// the rest of the app only ever asks `supabase.auth.currentUser`.
//
// A tester from the closed test still holds an ANONYMOUS user, with spots and
// a crew attached to its id. For them both ways LINK the identity to that user
// instead of signing in, which keeps the id and so keeps everything. Signing in
// as a fresh user over it would orphan it, the exact failure splash.dart has
// always refused to cause. `isAnonymous` is what tells the two cases apart.
//
// No password anywhere: Apple hands over an identity token, the email way
// sends a six digit code. A code is typed in the app, so nothing here needs a
// deep link or a redirect.

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'main.dart';

// Apple's native sheet exists on Apple platforms only. Android gets the email
// way alone until the web flow is set up, which needs a Services ID.
bool get appleSignInAvailable =>
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.macOS;

// A session that has no identity behind it yet: a closed test install, or no
// session at all. Linking is for the first, signing in for the second.
bool get holdsAnonymousSession {
  try {
    return supabase.auth.currentUser?.isAnonymous ?? false;
  } catch (_) {
    // No Supabase client, the widget test.
    return false;
  }
}

// Whether the session on this device belongs to a real account.
bool get signedInWithAccount {
  try {
    final user = supabase.auth.currentUser;
    return user != null && !user.isAnonymous;
  } catch (_) {
    return false;
  }
}

String _randomNonce([int length = 32]) {
  const chars =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._';
  final random = Random.secure();
  return List.generate(length, (_) => chars[random.nextInt(chars.length)])
      .join();
}

String _sha256(String input) => sha256.convert(utf8.encode(input)).toString();

// Throws SignInWithAppleAuthorizationException with code `canceled` when the
// player closes the sheet, which the caller treats as nothing happened.
Future<void> signInWithApple() async {
  final rawNonce = _randomNonce();
  final credential = await SignInWithApple.getAppleIDCredential(
    scopes: const [],
    nonce: _sha256(rawNonce),
  );
  final idToken = credential.identityToken;
  if (idToken == null) {
    throw const AuthException('Apple returned no identity token.');
  }
  if (holdsAnonymousSession) {
    await supabase.auth.linkIdentityWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );
  } else {
    await supabase.auth.signInWithIdToken(
      provider: OAuthProvider.apple,
      idToken: idToken,
      nonce: rawNonce,
    );
  }
}

// Sends the six digit code. On an anonymous session this is an email CHANGE on
// the existing user, which is how Supabase turns it into a permanent account
// without moving its id, checked on a local stack on 10 Oct 2026.
Future<void> sendEmailCode(String email) async {
  if (holdsAnonymousSession) {
    await supabase.auth.updateUser(UserAttributes(email: email));
  } else {
    await supabase.auth.signInWithOtp(email: email, shouldCreateUser: true);
  }
}

Future<void> confirmEmailCode(String email, String code) async {
  await supabase.auth.verifyOTP(
    email: email,
    token: code,
    type: holdsAnonymousSession ? OtpType.emailChange : OtpType.email,
  );
}
