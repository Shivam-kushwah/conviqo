import 'package:flutter/material.dart';

import '../../../core/models/user.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_url.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../files/presentation/media_viewer_screen.dart';

class ContactDetailsScreen extends StatelessWidget {
  final User? user;

  const ContactDetailsScreen({super.key, required this.user});

  String _statusLine(User u) {
    if (u.status == UserStatus.online) return 'Online';
    if (u.lastSeen != null) {
      return 'Last seen ${formatListTimestamp(u.lastSeen!)}';
    }
    return 'Offline';
  }

  @override
  Widget build(BuildContext context) {
    final u = user;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Contact info',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: u == null
          ? Center(
              child: Text(
                'Details unavailable',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          : _details(context, u),
    );
  }

  Widget _details(BuildContext context, User u) {
    final avatarId = fileIdFromUrl(u.profilePicUrl);
    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        const SizedBox(height: 24),
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: avatarId == null
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MediaViewerScreen(
                            attachmentId: avatarId,
                            title: u.username,
                          ),
                        ),
                      ),
                child: AppAvatar(
                  name: u.username,
                  radius: 56,
                  imageId: avatarId,
                  showOnlineDot: u.status == UserStatus.online,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                u.username,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _statusLine(u),
                style: TextStyle(
                  color: u.status == UserStatus.online
                      ? AppColors.online
                      : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        _section('INFO', [
          if (u.bio != null && u.bio!.trim().isNotEmpty)
            _infoTile(Icons.info_outline, 'About', u.bio!.trim()),
          _infoTile(Icons.alternate_email, 'Email', u.email),
          _infoTile(Icons.badge_outlined, 'Username', '@${u.username}'),
          if (u.role == UserRole.admin)
            _infoTile(Icons.verified_outlined, 'Role', 'Admin'),
        ]),
      ],
    );
  }

  Widget _section(String header, List<Widget> tiles) {
    final visible = tiles.whereType<Widget>().toList();
    final children = <Widget>[];
    for (var i = 0; i < visible.length; i++) {
      children.add(visible[i]);
      if (i != visible.length - 1) {
        children.add(Divider(height: 1, indent: 56, color: AppColors.divider));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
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

  Widget _infoTile(IconData icon, String label, String value) {
    return ListTile(
      leading: Icon(icon, color: AppColors.textSecondary),
      title: Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
      subtitle: Text(
        label,
        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
    );
  }
}
