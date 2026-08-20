import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';

import '../main.dart';
import '../theme.dart';
import 'invitation.dart';
import 'today.dart';

// Brand splash: Electric Violet background plus the brand icon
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
    _route();
  }

  // A returning player resumes: their anonymous session lives on the device,
  // so they land on Today with their name and their spots intact. Only a
  // device with no session, or one whose player never joined a crew, gets
  // the invite screen. The splash holds its full beat either way, the
  // lookup runs underneath it rather than after it.
  Future<void> _route() async {
    final results = await Future.wait<Object?>([
      Future<void>.delayed(const Duration(milliseconds: 1800)),
      _hasCrew(),
    ]);
    if (!mounted) return;
    final resume = results[1] == true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => resume ? const TodayScreen() : const InvitationScreen(),
      ),
    );
  }

  // Does this device already hold a session attached to a crew? On a network
  // failure we answer YES rather than no: sending a player who has a live
  // session back through onboarding would mint a second anonymous player and
  // orphan every spot the first one posted. Today has its own Retry.
  Future<bool> _hasCrew() async {
    final String uid;
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return false;
      uid = user.id;
    } catch (e) {
      // No client at all, which happens in the widget test where Supabase is
      // never initialized. Nothing to resume, so onboarding it is.
      debugPrint('[splash] no Supabase client: $e');
      return false;
    }
    try {
      final player = await supabase
          .from('players')
          .select('group_id')
          .eq('id', uid)
          .maybeSingle();
      return player?['group_id'] != null;
    } catch (e) {
      debugPrint('[splash] crew lookup failed: $e');
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SpotColors.electricViolet,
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
            // The brand icon as is. Its violet square melts into the
            // background, leaving the "a" and its lime pin.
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
