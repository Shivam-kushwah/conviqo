import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/time_format.dart';
import '../../../../core/widgets/authed_image.dart';
import '../../../files/data/attachment_opener.dart';
import '../../../files/presentation/media_viewer_screen.dart';
import '../../domain/message.dart';

class MessageBubble extends StatelessWidget {
  final Message message;
  final bool mine;

  final bool showSender;

  final bool showSeen;

  final double fontScale;

  final VoidCallback? onRetry;

  final VoidCallback? onLongPress;

  const MessageBubble({
    super.key,
    required this.message,
    required this.mine,
    this.showSender = false,
    this.showSeen = false,
    this.fontScale = 1.0,
    this.onRetry,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    if (message.isSystem) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.divider,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            message.content,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
      );
    }

    final bg = mine ? AppColors.bubbleOutgoing : AppColors.bubbleIncoming;
    final fg = mine
        ? AppColors.bubbleOutgoingText
        : AppColors.bubbleIncomingText;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(mine ? 16 : 4),
      bottomRight: Radius.circular(mine ? 4 : 16),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: message.isFailed ? onRetry : null,
        onLongPress: message.isSystem ? null : onLongPress,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 12),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(color: bg, borderRadius: radius),
          child: Column(
            crossAxisAlignment: mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (showSender && !mine)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    message.sender.username,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              if (message.deleted)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.do_not_disturb_alt,
                      size: 14,
                      color: fg.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'This message was deleted',
                      style: TextStyle(
                        color: fg.withValues(alpha: 0.7),
                        fontSize: 14 * fontScale,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                )
              else ...[
                if (message.attachment != null) ...[
                  _attachment(context, fg),
                  if (message.content.isNotEmpty) const SizedBox(height: 6),
                ],
                if (message.content.isNotEmpty)
                  Text(
                    message.content,
                    style: TextStyle(color: fg, fontSize: 15 * fontScale),
                  ),
              ],
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatBubbleTime(message.createdAt),
                    style: TextStyle(
                      fontSize: 10,
                      color: fg.withValues(alpha: 0.7),
                    ),
                  ),
                  if (mine && !message.deleted) ...[
                    const SizedBox(width: 4),
                    _statusIcon(fg),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusIcon(Color fg) {
    switch (message.status) {
      case MessageStatus.sending:
        return Icon(Icons.schedule, size: 13, color: fg.withValues(alpha: 0.7));
      case MessageStatus.failed:
        return const Icon(
          Icons.error_outline,
          size: 14,
          color: Color(0xFFFFCDD2),
        );
      case MessageStatus.sent:
        return Icon(
          showSeen ? Icons.done_all : Icons.done,
          size: 14,
          color: fg.withValues(alpha: showSeen ? 1.0 : 0.7),
        );
    }
  }

  Widget _attachment(BuildContext context, Color fg) {
    final a = message.attachment!;
    if (message.type == MessageType.image) {
      return GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                MediaViewerScreen(attachmentId: a.id, title: a.name),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AuthedImage(attachmentId: a.id, width: 220, height: 220),
        ),
      );
    }
    return GestureDetector(
      onTap: () => openAttachment(context, a),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_fileIcon(a.name), color: fg),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                  ),
                  Text(
                    [
                      _fileSize(a.sizeBytes),
                      'Tap to open',
                    ].where((s) => s.isNotEmpty).join('  ·  '),
                    style: TextStyle(
                      color: fg.withValues(alpha: 0.7),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _fileIcon(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      case 'doc':
      case 'docx':
      case 'txt':
      case 'rtf':
        return Icons.description_outlined;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return Icons.table_chart_outlined;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow_outlined;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.folder_zip_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  String _fileSize(int bytes) {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
