import 'package:flutter/material.dart';

import '../services/app_lock_service.dart';
import '../widgets/rupeeradar_logo.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  final _pinController = TextEditingController();
  final _lockService = AppLockService.instance;
  String? _error;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _tryBiometric();
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _tryBiometric() async {
    if (!_lockService.useBiometric || !_lockService.hasPin) return;
    final ok = await _lockService.authenticateWithBiometric();
    if (ok && mounted) {
      _lockService.unlock();
      widget.onUnlocked();
    }
  }

  void _unlockWithPin() {
    final pin = _pinController.text.trim();
    if (_lockService.verifyPin(pin)) {
      _lockService.unlock();
      widget.onUnlocked();
      return;
    }
    setState(() {
      _error = 'Incorrect PIN';
      _pinController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RupeeRadarLogo.brandBlue,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const RupeeRadarLogo(size: 90, showLabel: true),
              const SizedBox(height: 32),
              const Text(
                'RupeeRadar is locked',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _pinController,
                obscureText: _obscure,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Enter PIN',
                  labelStyle: const TextStyle(color: Colors.white70),
                  errorText: _error,
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off, color: Colors.white70),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: Colors.white),
                  ),
                ),
                onSubmitted: (_) => _unlockWithPin(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _unlockWithPin,
                child: const Text('Unlock'),
              ),
              if (_lockService.useBiometric) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _tryBiometric,
                  icon: const Icon(Icons.fingerprint, color: Colors.white),
                  label: const Text('Use fingerprint', style: TextStyle(color: Colors.white)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.white54),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
