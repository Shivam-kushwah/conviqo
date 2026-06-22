import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/chat_prefs_controller.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/file_url.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../auth/state/auth_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System default';
    }
  }

  Future<void> _pickTheme() async {
    final controller = context.read<ThemeController>();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: RadioGroup<ThemeMode>(
            groupValue: controller.mode,
            onChanged: (value) {
              if (value != null) controller.setMode(value);
              Navigator.of(sheetContext).pop();
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(
                    'Theme',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                for (final mode in ThemeMode.values)
                  RadioListTile<ThemeMode>(
                    value: mode,
                    activeColor: AppColors.primary,
                    title: Text(
                      _themeLabel(mode),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    subtitle: mode == ThemeMode.system
                        ? Text(
                            'Follow your device setting',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          )
                        : null,
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pickFont() async {
    final prefs = context.read<ChatPrefsController>();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: RadioGroup<double>(
            groupValue: prefs.fontScale,
            onChanged: (value) {
              if (value != null) prefs.setFontScale(value);
              Navigator.of(sheetContext).pop();
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(
                    'Chat font size',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                for (final scale in ChatPrefsController.fontScales)
                  RadioListTile<double>(
                    value: scale,
                    activeColor: AppColors.primary,
                    title: Text(
                      ChatPrefsController.fontLabelFor(scale),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                        fontSize: 15 * scale,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _toggleNotifications(bool enabled) async {
    try {
      await context.read<AuthProvider>().setNotifications(enabled);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final name = user?.username ?? 'Your Name';
    final subtitle = (user?.bio?.isNotEmpty ?? false)
        ? user!.bio!
        : '@${user?.username ?? 'conviqo'}';
    final avatarId = fileIdFromUrl(user?.profilePicUrl);
    final notificationsOn = user?.notificationsEnabled ?? true;
    final prefs = context.watch<ChatPrefsController>();
    final hasWallpaper = prefs.wallpaperPath != null;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Settings',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          const SizedBox(height: 12),
          _ProfileCard(
            name: name,
            subtitle: subtitle,
            avatarId: avatarId,
            onTap: () => context.push('/profile/edit'),
          ),
          _section('ACCOUNT', [
            _tile(
              icon: Icons.block,
              title: 'Blocked users',
              subtitle: 'Manage who you\'ve blocked',
              onTap: () => context.push('/settings/blocked'),
            ),
          ]),
          _section('NOTIFICATIONS', [
            _tile(
              icon: Icons.notifications_active_outlined,
              title: 'Push notifications',
              subtitle: 'Receive alerts for new messages',
              trailing: Switch(
                value: notificationsOn,
                activeThumbColor: AppColors.primary,
                onChanged: _toggleNotifications,
              ),
            ),
            _tile(
              icon: Icons.volume_up_outlined,
              title: 'Sound',
              subtitle: 'Play a tone for new messages',
              trailing: Switch(
                value: prefs.soundEnabled,
                activeThumbColor: AppColors.primary,
                onChanged: prefs.setSound,
              ),
            ),
            _tile(
              icon: Icons.vibration,
              title: 'Vibration',
              subtitle: 'Tactile haptic feedback',
              trailing: Switch(
                value: prefs.vibrationEnabled,
                activeThumbColor: AppColors.primary,
                onChanged: prefs.setVibration,
              ),
            ),
          ]),
          _section('APPEARANCE', [
            _tile(
              icon: Icons.brightness_6_outlined,
              title: 'Theme',
              subtitle: _themeLabel(context.watch<ThemeController>().mode),
              onTap: _pickTheme,
            ),
            _tile(
              icon: Icons.wallpaper_outlined,
              title: 'Wallpaper',
              subtitle: hasWallpaper
                  ? 'Custom background set'
                  : 'Set a chat background',
              onTap: () => context.push('/settings/wallpaper'),
            ),
            _tile(
              icon: Icons.text_fields,
              title: 'Chat Font',
              subtitle: '${prefs.fontLabel} message text size',
              onTap: _pickFont,
            ),
          ]),
          _section('ABOUT', [
            _tile(
              icon: Icons.info_outline,
              title: 'Version',
              subtitle: 'Conviqo v1.1.3',
            ),
            _tile(
              icon: Icons.description_outlined,
              title: 'Terms of Service',
              subtitle: 'Legal and usage guidelines',
              onTap: () => context.push('/settings/terms'),
            ),
            _tile(
              icon: Icons.info_outline,
              title: 'About',
              subtitle: 'About this project and its creator',
              onTap: () => context.push('/settings/about'),
            ),
          ]),
          const SizedBox(height: 16),
          _LogoutButton(onTap: () => context.read<AuthProvider>().logout()),
        ],
      ),
    );
  }

  Widget _section(String header, List<Widget> tiles) {
    final children = <Widget>[];
    for (var i = 0; i < tiles.length; i++) {
      children.add(tiles[i]);
      if (i != tiles.length - 1) {
        children.add(Divider(height: 1, indent: 56, color: AppColors.divider));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: Text(
            header,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.textSecondary),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      trailing:
          trailing ?? Icon(Icons.chevron_right, color: AppColors.textSecondary),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  final String name;
  final String subtitle;
  final int? avatarId;
  final VoidCallback onTap;
  const _ProfileCard({
    required this.name,
    required this.subtitle,
    required this.avatarId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              children: [
                AppAvatar(name: name, radius: 40, imageId: avatarId),
                const SizedBox(height: 14),
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tap to edit profile',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  final VoidCallback onTap;
  const _LogoutButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.logout, color: AppColors.danger, size: 20),
                SizedBox(width: 8),
                Text(
                  'Logout',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
