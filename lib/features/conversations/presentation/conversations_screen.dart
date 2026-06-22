import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/models/load_status.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/file_url.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/pill_chip.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/state/auth_provider.dart';
import '../../people/data/user_repository.dart';
import '../domain/conversation.dart';
import '../state/conversations_provider.dart';
import 'widgets/conversation_tile.dart';
import 'widgets/delete_chat_sheet.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final p = context.read<ConversationsProvider>();
      if (p.status == LoadStatus.idle) p.load();
    });
  }

  void _openConversation(Conversation c) {
    context.read<ConversationsProvider>().markReadLocally(c.id);
    context.push('/chat/${c.id}', extra: c);
  }

  Future<void> _onLongPress(Conversation c) async {
    final provider = context.read<ConversationsProvider>();
    final currentUserId = context.read<AuthProvider>().user?.id ?? -1;
    final action = await showConversationActionsDialog(
      context,
      isGroup: c.isGroup,
      blocked: c.blocked,
      pinned: provider.isPinned(c.id),
      title: c.displayName(currentUserId),
    );
    if (action == null || !mounted) return;
    switch (action) {
      case ConversationAction.pin:
      case ConversationAction.unpin:
        await provider.togglePin(c.id);
        break;
      case ConversationAction.makeGroup:
        context.push('/groups/new');
        break;
      case ConversationAction.delete:
        await _deleteChat(c);
        break;
      case ConversationAction.block:
        await _setBlock(c, true, currentUserId);
        break;
      case ConversationAction.unblock:
        await _setBlock(c, false, currentUserId);
        break;
    }
  }

  Future<void> _deleteChat(Conversation c) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete chat?'),
        content: const Text(
          'This removes the chat and its history from your device. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final provider = context.read<ConversationsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await provider.delete(c.id);
      messenger.showSnackBar(const SnackBar(content: Text('Chat deleted')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _setBlock(Conversation c, bool block, int currentUserId) async {
    final other = c.other(currentUserId);
    if (other == null) return;
    final repo = context.read<UserRepository>();
    final provider = context.read<ConversationsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (block) {
        await repo.block(other.id);
      } else {
        await repo.unblock(other.id);
      }
      await provider.load();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            block ? 'Blocked ${other.username}' : 'Unblocked ${other.username}',
          ),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ConversationsProvider>();
    final currentUserId = context.read<AuthProvider>().user?.id ?? -1;

    return Scaffold(
      backgroundColor: AppColors.surface,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        onPressed: () => context.go('/people'),
        child: const Icon(Icons.edit_outlined, color: Colors.white),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _Header(),
            _FilterBar(selected: provider.filter, onSelect: provider.setFilter),
            Expanded(child: _body(provider, currentUserId)),
          ],
        ),
      ),
    );
  }

  Widget _body(ConversationsProvider provider, int currentUserId) {
    switch (provider.status) {
      case LoadStatus.idle:
      case LoadStatus.loading:
        return const LoadingView();
      case LoadStatus.error:
        return StateView.connectionLost(onRetry: provider.load);
      case LoadStatus.loaded:
        if (provider.isEmpty) {
          return StateView.noChats(onStart: () => context.go('/people'));
        }
        final items = provider.visible;
        if (items.isEmpty) {
          return Center(
            child: Text(
              _emptyFilterText(provider.filter),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: provider.load,
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: items.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, indent: 84, color: AppColors.divider),
            itemBuilder: (_, i) => ConversationTile(
              conversation: items[i],
              currentUserId: currentUserId,
              pinned: provider.isPinned(items[i].id),
              onTap: () => _openConversation(items[i]),
              onLongPress: () => _onLongPress(items[i]),
            ),
          ),
        );
    }
  }

  String _emptyFilterText(ConversationFilter f) {
    switch (f) {
      case ConversationFilter.unread:
        return 'No unread chats.';
      case ConversationFilter.groups:
        return 'No group chats yet.';
      case ConversationFilter.pinned:
        return 'No pinned chats.\nLong-press a chat to pin it.';
      case ConversationFilter.all:
        return 'Nothing here for this filter.';
    }
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.push('/profile/edit'),
            child: AppAvatar(
              name: user?.username ?? '?',
              radius: 20,
              imageId: fileIdFromUrl(user?.profilePicUrl),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Messages',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 24,
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.search, color: AppColors.textPrimary),
            onPressed: () => context.go('/people'),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: AppColors.textPrimary),
            onSelected: (v) {
              if (v == 'new_group') context.push('/groups/new');
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'new_group', child: Text('New group')),
            ],
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final ConversationFilter selected;
  final ValueChanged<ConversationFilter> onSelect;

  const _FilterBar({required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    const items = [
      ('All', ConversationFilter.all),
      ('Unread', ConversationFilter.unread),
      ('Groups', ConversationFilter.groups),
      ('Pinned', ConversationFilter.pinned),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Row(
        children: [
          for (final (label, f) in items)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PillChip(
                label: label,
                selected: f == selected,
                onTap: () => onSelect(f),
              ),
            ),
        ],
      ),
    );
  }
}
