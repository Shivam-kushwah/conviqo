import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_url.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../auth/state/auth_provider.dart';
import '../../files/data/file_repository.dart';
import '../../files/presentation/media_viewer_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _username;
  late final TextEditingController _bio;
  bool _saving = false;
  bool _uploadingAvatar = false;
  String? _usernameError;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _username = TextEditingController(text: user?.username ?? '');
    _bio = TextEditingController(text: user?.bio ?? '');
  }

  @override
  void dispose() {
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _onAvatarTap() async {
    final user = context.read<AuthProvider>().user;
    final avatarId = fileIdFromUrl(user?.profilePicUrl);
    if (avatarId == null) {
      await _changeAvatar();
      return;
    }
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.visibility_outlined),
              title: const Text('View photo'),
              onTap: () => Navigator.pop(ctx, 'view'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Change photo'),
              onTap: () => Navigator.pop(ctx, 'change'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (choice == 'view') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MediaViewerScreen(
            attachmentId: avatarId,
            title: user?.username ?? 'Photo',
          ),
        ),
      );
    } else if (choice == 'change') {
      await _changeAvatar();
    }
  }

  Future<void> _changeAvatar() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x == null || !mounted) return;
    setState(() => _uploadingAvatar = true);
    try {
      final att = await context.read<FileRepository>().upload(
        x.path,
        filename: x.name,
      );
      if (!mounted) return;
      await context.read<AuthProvider>().setAvatar(att.id);
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _usernameError = null;
    });
    try {
      await context.read<AuthProvider>().updateProfile(
        username: _username.text.trim(),
        bio: _bio.text.trim(),
      );
      if (!mounted) return;
      _snack('Profile updated');
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _usernameError = e.fieldErrors?['username']);
      if (_usernameError == null) _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final avatarId = fileIdFromUrl(user?.profilePicUrl);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          Center(
            child: GestureDetector(
              onTap: _uploadingAvatar ? null : _onAvatarTap,
              child: Stack(
                children: [
                  AppAvatar(
                    name: user?.username ?? '',
                    radius: 48,
                    imageId: avatarId,
                  ),
                  if (_uploadingAvatar)
                    const Positioned.fill(
                      child: CircleAvatar(
                        backgroundColor: Colors.black45,
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                  const Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.primary,
                      child: Icon(
                        Icons.camera_alt,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _username,
            decoration: InputDecoration(
              labelText: 'Username',
              prefixIcon: const Icon(Icons.alternate_email),
              errorText: _usernameError,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _bio,
            maxLength: 280,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Bio',
              hintText: 'Tell people a bit about yourself',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save changes'),
          ),
        ],
      ),
    );
  }
}
