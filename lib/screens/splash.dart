import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme.dart';
import 'invitation.dart';

// Splash brand: fond Brat Lime + icone de marque (assets/brand/spot_a_icon.svg).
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

  // Demo: on ouvre TOUJOURS sur "Join the crew" (maquette Landing invite),
  // meme si une session existe, pour que la journey soit rejouable telle
  // quelle. La remise a zero de l'etat passe par "Restart demo" (crew page).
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
            // L'icone de marque telle quelle (le carre lime se fond dans le
            // fond, il reste le "a" et son pin vert).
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
