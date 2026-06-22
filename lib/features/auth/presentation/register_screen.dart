import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../files/data/file_repository.dart';
import '../state/auth_provider.dart';
import 'widgets/labeled_text_field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  String? _confirmError;

  String? _avatarPath;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x == null || !mounted) return;
    setState(() => _avatarPath = x.path);
  }

  Future<void> _submit(AuthProvider auth) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _confirmError = _confirm.text != _password.text
          ? 'Passwords do not match'
          : null;
    });
    if (_confirmError != null) return;

    final fileRepo = context.read<FileRepository>();
    final avatarPath = _avatarPath;

    final ok = await auth.register(
      username: _name.text.trim(),
      email: _email.text.trim(),
      password: _password.text,
    );

    if (ok && avatarPath != null) {
      try {
        final att = await fileRepo.upload(avatarPath);
        await auth.setAvatar(att.id);
      } on ApiException catch (_) {}
    }

    if (ok && mounted) context.go('/verify-email');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final fieldErrors = auth.fieldErrors;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Center(
                child: _AvatarPicker(
                  imagePath: _avatarPath,
                  onTap: _pickAvatar,
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  'Create Account',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  'Join the Conviqo community today.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
              const SizedBox(height: 28),
              if (auth.errorMessage != null &&
                  (fieldErrors == null || fieldErrors.isEmpty))
                _ErrorBanner(message: auth.errorMessage!),
              LabeledTextField(
                label: 'Username',
                hint: 'unique_username',
                icon: Icons.alternate_email,
                fillColor: AppColors.fieldFill,
                controller: _name,
                errorText: fieldErrors?['username'],
              ),
              const SizedBox(height: 16),
              LabeledTextField(
                label: 'Email Address',
                hint: 'name@company.com',
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                fillColor: AppColors.fieldFill,
                controller: _email,
                errorText: fieldErrors?['email'],
              ),
              const SizedBox(height: 16),
              LabeledTextField(
                label: 'Password',
                hint: '••••••••',
                icon: Icons.lock_outline,
                obscure: true,
                fillColor: AppColors.fieldFill,
                controller: _password,
                errorText: fieldErrors?['password'],
              ),
              const SizedBox(height: 16),
              LabeledTextField(
                label: 'Confirm Password',
                hint: '••••••••',
                icon: Icons.shield_outlined,
                obscure: true,
                fillColor: AppColors.fieldFill,
                controller: _confirm,
                errorText: _confirmError,
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: auth.isSubmitting ? null : () => _submit(auth),
                child: auth.isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Create Account'),
              ),
              const SizedBox(height: 20),
              Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('Already have an account? '),
                    GestureDetector(
                      onTap: () {
                        context.read<AuthProvider>().clearErrors();
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/login');
                        }
                      },
                      child: const Text(
                        'Login',
                        style: TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarPicker extends StatelessWidget {
  final String? imagePath;
  final VoidCallback onTap;

  const _AvatarPicker({required this.imagePath, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasImage = imagePath != null;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.fieldFill,
                shape: BoxShape.circle,
                image: hasImage
                    ? DecorationImage(
                        image: FileImage(File(imagePath!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: hasImage
                  ? null
                  : Icon(
                      Icons.person,
                      size: 44,
                      color: AppColors.textSecondary,
                    ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
                child: Icon(
                  hasImage ? Icons.edit : Icons.add,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
