import 'package:flutter/material.dart';

import '../main.dart';

// Throwaway check screen: confirms Supabase init and anonymous sign-in
// work on the device.
// ORPHAN, nothing imports this. Kept per the CLAUDE.md no-delete rule.
class SmokeTestPage extends StatefulWidget {
  const SmokeTestPage({super.key});

  @override
  State<SmokeTestPage> createState() => _SmokeTestPageState();
}

class _SmokeTestPageState extends State<SmokeTestPage> {
  String _status = 'Connexion...';
  String? _userId;
  bool _ok = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  Future<void> _connect() async {
    try {
      final existing = supabase.auth.currentUser;
      if (existing != null) {
        setState(() {
          _ok = true;
          _userId = existing.id;
          _status = 'Deja connecte (session restauree)';
        });
        return;
      }
      final res = await supabase.auth.signInAnonymously();
      setState(() {
        _ok = true;
        _userId = res.user?.id;
        _status = 'Sign-in anonyme OK';
      });
    } catch (e) {
      setState(() {
        _ok = false;
        _status = 'Echec: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Spot a, smoke test')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: .center,
            children: [
              Icon(
                _ok ? Icons.check_circle : Icons.sync,
                size: 64,
                color: _ok ? Colors.green : Colors.grey,
              ),
              const SizedBox(height: 16),
              Text(
                _status,
                textAlign: .center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (_userId != null)
                Text(
                  'player id: $_userId',
                  textAlign: .center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
