import 'package:flutter/material.dart';

import '../../../../core/models/user.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/time_format.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../chat/domain/message.dart';
import '../../domain/conversation.dart';

class ConversationTile extends StatelessWidget {
  final Conversation conversation;
  final int currentUserId;
  final bool pinned;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ConversationTile({
    super.key,
    required this.conversation,
    required this.currentUserId,
    this.pinned = false,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final c = conversation;
    final baseName = c.displayName(currentUserId);
    final last = c.lastMessage;
    final preview = _preview(c, last);
    final unread = c.unreadCount;
    final hasUnread = unread > 0;
    final other = c.isGroup ? null : c.other(currentUserId);
    final online = other?.status == UserStatus.online;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            AppAvatar(
              name: baseName,
              radius: 26,
              imageId: c.avatarAttachmentId(currentUserId),
              icon: c.isGroup ? Icons.groups : null,
              showOnlineDot: online,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          baseName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (c.isGroup) ...[
                        const SizedBox(width: 5),
                        Text(
                          '(Group)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (pinned) ...[
                        const SizedBox(width: 5),
                        Transform.rotate(
                          angle: 0.785398,
                          child: Icon(
                            Icons.push_pin,
                            size: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: hasUnread
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                      fontWeight: hasUnread
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  last != null ? formatListTimestamp(last.createdAt) : '',
                  style: TextStyle(
                    fontSize: 12,
                    color: hasUnread
                        ? AppColors.primary
                        : AppColors.textSecondary,
                    fontWeight: hasUnread ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 6),
                if (hasUnread)
                  Container(
                    constraints: const BoxConstraints(minWidth: 20),
                    height: 20,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: AppColors.unreadBadge,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      unread > 99 ? '99+' : '$unread',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  const SizedBox(height: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _preview(Conversation c, Message? last) {
    if (last != null && last.content.isNotEmpty) {
      if (c.isGroup && last.sender.id != currentUserId) {
        return '${last.sender.username}: ${last.content}';
      }
      return last.content;
    }
    return c.isGroup
        ? '${c.participants.length} members'
        : 'Tap to start chatting';
  }
}
