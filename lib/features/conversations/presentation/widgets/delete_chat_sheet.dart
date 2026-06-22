import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

enum DeleteChatChoice { forMe, forEveryone }

enum ConversationAction { pin, unpin, makeGroup, delete, block, unblock }

Future<ConversationAction?> showConversationActionsDialog(
  BuildContext context, {
  required bool isGroup,
  required bool blocked,
  required bool pinned,
  String? title,
}) {
  return showDialog<ConversationAction>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 48, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          _ActionRow(
            icon: pinned ? Icons.push_pin : Icons.push_pin_outlined,
            label: pinned ? 'Unpin Chat' : 'Pin Chat',
            onTap: () => Navigator.pop(
              ctx,
              pinned ? ConversationAction.unpin : ConversationAction.pin,
            ),
          ),
          if (!isGroup)
            _ActionRow(
              icon: Icons.group_add_outlined,
              label: 'Make Group',
              onTap: () => Navigator.pop(ctx, ConversationAction.makeGroup),
            ),
          if (!isGroup)
            _ActionRow(
              icon: blocked ? Icons.lock_open_outlined : Icons.block,
              label: blocked ? 'Unblock User' : 'Block User',
              onTap: () => Navigator.pop(
                ctx,
                blocked ? ConversationAction.unblock : ConversationAction.block,
              ),
            ),
          _ActionRow(
            icon: Icons.delete_outline,
            label: 'Delete Chat',
            danger: true,
            onTap: () => Navigator.pop(ctx, ConversationAction.delete),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final VoidCallback onTap;

  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? AppColors.danger : AppColors.textPrimary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: color),
            const SizedBox(width: 18),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<DeleteChatChoice?> showDeleteMessageSheet(
  BuildContext context, {
  required bool canDeleteForEveryone,
}) {
  return showModalBottomSheet<DeleteChatChoice>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Delete message',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(
              Icons.person_off_outlined,
              color: AppColors.danger,
            ),
            title: const Text('Delete for me'),
            onTap: () => Navigator.pop(ctx, DeleteChatChoice.forMe),
          ),
          if (canDeleteForEveryone)
            ListTile(
              leading: const Icon(
                Icons.delete_forever_outlined,
                color: AppColors.danger,
              ),
              title: const Text('Delete for everyone'),
              onTap: () => Navigator.pop(ctx, DeleteChatChoice.forEveryone),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
