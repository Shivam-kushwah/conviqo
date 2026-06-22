import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/models/load_status.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_url.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/state_views.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/domain/member.dart';
import '../../conversations/state/conversations_provider.dart';
import '../../files/data/file_repository.dart';
import '../../people/data/user_repository.dart';
import '../state/group_info_provider.dart';

class GroupInfoScreen extends StatefulWidget {
  final Conversation? conversation;
  const GroupInfoScreen({super.key, this.conversation});

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  late String _groupName = widget.conversation?.name ?? 'Group';
  late int? _iconId = fileIdFromUrl(widget.conversation?.imageUrl);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<GroupInfoProvider>().load(),
    );
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _rename(GroupInfoProvider p) async {
    final controller = TextEditingController(text: _groupName);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename group'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Group name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || name == _groupName) return;
    if (await p.rename(name)) {
      setState(() => _groupName = name);
    } else {
      _snack(p.error ?? 'Could not rename group.');
    }
  }

  Future<void> _changeIcon(GroupInfoProvider p) async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (x == null || !mounted) return;
    try {
      final att = await context.read<FileRepository>().upload(
        x.path,
        filename: x.name,
      );
      if (await p.setIcon(att.id)) {
        setState(() => _iconId = att.id);
      } else {
        _snack(p.error ?? 'Could not update icon.');
      }
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _addMember(GroupInfoProvider p) async {
    final userRepo = context.read<UserRepository>();
    final controller = TextEditingController();
    final query = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add member'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Exact username or email',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (query == null || query.isEmpty) return;
    try {
      final found = await userRepo.search(query);
      if (found.isEmpty) {
        _snack('No user found for "$query".');
        return;
      }
      if (await p.addMembers([found.first.id])) {
        _snack('${found.first.username} added.');
      } else {
        _snack(p.error ?? 'Could not add member.');
      }
    } on ApiException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _leave(GroupInfoProvider p) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Leave group?'),
        content: const Text(
          'You will stop receiving messages from this group.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (await p.leave()) {
      if (!mounted) return;
      context.read<ConversationsProvider>().load();
      context.go('/chats');
    } else {
      _snack(p.error ?? 'Could not leave the group.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<GroupInfoProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Group Info',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (p.amAdmin)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _rename(p),
            ),
        ],
      ),
      body: _body(p),
    );
  }

  Widget _body(GroupInfoProvider p) {
    if (p.status == LoadStatus.loading || p.status == LoadStatus.idle) {
      return const LoadingView();
    }
    if (p.status == LoadStatus.error && p.members.isEmpty) {
      return StateView.connectionLost(onRetry: p.load);
    }
    return ListView(
      children: [
        const SizedBox(height: 16),
        Center(
          child: Column(
            children: [
              GestureDetector(
                onTap: p.amAdmin && !p.busy ? () => _changeIcon(p) : null,
                child: Stack(
                  children: [
                    AppAvatar(
                      name: _groupName,
                      radius: 40,
                      imageId: _iconId,
                      icon: _iconId == null ? Icons.groups : null,
                    ),
                    if (p.amAdmin)
                      const Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.primary,
                          child: Icon(
                            Icons.camera_alt,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _groupName,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${p.members.length} members',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (p.amAdmin)
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE3EDFF),
              child: Icon(Icons.person_add, color: AppColors.primary),
            ),
            title: const Text(
              'Add members',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            onTap: p.busy ? null : () => _addMember(p),
          ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text(
            'MEMBERS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        for (final m in p.members) _memberTile(p, m),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            onPressed: p.busy ? null : () => _leave(p),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              minimumSize: const Size.fromHeight(48),
              side: BorderSide(color: AppColors.danger.withValues(alpha: 0.4)),
            ),
            icon: const Icon(Icons.logout),
            label: const Text('Leave group'),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _memberTile(GroupInfoProvider p, Member m) {
    final isMe = m.user.id == p.currentUserId;
    return ListTile(
      leading: AppAvatar(name: m.user.username, radius: 22),
      title: Text(
        isMe ? '${m.user.username} (You)' : m.user.username,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(m.user.email),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.isAdmin)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFE3EDFF),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Admin',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (p.amAdmin && !isMe)
            PopupMenuButton<String>(
              enabled: !p.busy,
              onSelected: (v) => _onMemberAction(p, m, v),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'role',
                  child: Text(m.isAdmin ? 'Dismiss as admin' : 'Make admin'),
                ),
                const PopupMenuItem(value: 'remove', child: Text('Remove')),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _onMemberAction(
    GroupInfoProvider p,
    Member m,
    String action,
  ) async {
    bool ok;
    if (action == 'role') {
      ok = await p.changeRole(
        m.user.id,
        m.isAdmin ? MemberRole.member : MemberRole.admin,
      );
    } else {
      ok = await p.removeMember(m.user.id);
    }
    if (!ok) _snack(p.error ?? 'Action failed.');
  }
}
