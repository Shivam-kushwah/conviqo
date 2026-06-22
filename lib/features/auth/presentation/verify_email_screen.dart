import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../data/auth_repository.dart';
import '../state/auth_provider.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String? token;

  const VerifyEmailScreen({super.key, this.token});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _checking = false;
  bool _resending = false;
  String? _error;
  String? _info;

  Future<void> _checkVerified() async {
    setState(() {
      _checking = true;
      _error = null;
      _info = null;
    });
    final auth = context.read<AuthProvider>();
    await auth.reloadUser();
    if (!mounted) return;
    setState(() => _checking = false);
    if (auth.user?.emailVerified ?? false) {
      context.go('/chats');
    } else {
      setState(
        () => _error =
            "Your email isn't verified yet. Open the link in the email we sent, "
            'then tap this again.',
      );
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await auth.logout();
    if (!mounted) return;
    context.go('/login');
  }

  Future<void> _resend() async {
    final auth = context.read<AuthProvider>();
    final email = auth.user?.email;
    if (email == null) {
      setState(() => _error = 'Please log in to resend the verification email');
      return;
    }
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      await context.read<AuthRepository>().resendVerification(email);
      if (!mounted) return;
      setState(() {
        _resending = false;
        _info = 'Verification email sent to $email';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _resending = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = context.watch<AuthProvider>().user?.email;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Log out',
          onPressed: _logout,
        ),
        title: const Text('Verify Email'),
        foregroundColor: AppColors.primary,
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              const Center(
                child: Icon(
                  Icons.mark_email_unread_outlined,
                  size: 64,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'Verify your email',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  email != null
                      ? "We've sent a verification link to $email. Open it to "
                            'verify your account, then come back and tap '
                            '"I\'ve verified".'
                      : "We've sent you a verification link. Open it to verify "
                            'your account, then come back and tap "I\'ve verified".',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 16),
              _Banner(
                message:
                    "Didn't get the email? Please check your Spam / "
                    'Junk / Promotions folder too.',
                danger: false,
              ),
              const SizedBox(height: 8),
              if (_error != null) _Banner(message: _error!, danger: true),
              if (_info != null) _Banner(message: _info!, danger: false),
              FilledButton(
                onPressed: _checking ? null : _checkVerified,
                child: _checking
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text("I've verified"),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _resending ? null : _resend,
                child: _resending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Resend email'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  final String message;
  final bool danger;
  const _Banner({required this.message, required this.danger});

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            danger ? Icons.error_outline : Icons.info_outline,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: TextStyle(color: color)),
          ),
        ],
      ),
    );
  }
}
