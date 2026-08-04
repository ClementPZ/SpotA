import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';
import 'invitation.dart';

// Brand splash: Brat Lime background plus the brand icon
// (assets/brand/spot_a_icon.svg).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 1800), _next);
  }

  // Demo: we ALWAYS open on "Join the crew" (Landing invite mockup), even
  // when a session already exists, so the journey stays replayable as is.
  // Resetting state goes through "Restart demo" on the crew page.
  void _next() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const InvitationScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SpotColors.bratLime,
      body: Center(
        child: Column(
          mainAxisAlignment: .center,
          children: [
            Text(
              'Spot',
              style: GoogleFonts.tikTokSans(
                fontSize: 72,
                fontWeight: FontWeight.w800,
                color: SpotColors.black,
                height: 1,
              ),
            ),
            const SizedBox(height: 32),
            // The brand icon as is. Its lime square melts into the
            // background, leaving the "a" and its green pin.
            SvgPicture.asset(
              'assets/brand/spot_a_icon.svg',
              width: 240,
              height: 240,
            ),
          ],
        ),
      ),
    );
  }
}
