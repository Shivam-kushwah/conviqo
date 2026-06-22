import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/models/load_status.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/chat_prefs_controller.dart';
import '../../../core/utils/time_format.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/state_views.dart';
import '../../../realtime/realtime_client.dart';
import '../../../realtime/realtime_events.dart';
import '../../auth/state/auth_provider.dart';
import '../../conversations/domain/conversation.dart';
import '../../conversations/presentation/widgets/delete_chat_sheet.dart';
import '../../call/state/call_provider.dart';
import '../../conversations/state/conversations_provider.dart';
import '../../files/presentation/media_viewer_screen.dart';
import '../../notifications/local_notifications.dart';
import '../../people/data/user_repository.dart';
import '../domain/message.dart';
import '../state/chat_provider.dart';
import 'widgets/attachment_preview_screen.dart';
import 'widgets/message_bubble.dart';

class ChatScreen extends StatefulWidget {
  final Conversation? conversation;

  const ChatScreen({super.key, this.conversation});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  StreamSubscription<GroupEvent>? _groupSub;
  late final int _conversationId;
  Conversation? _conv;
  int? _otherUserId;
  bool _blocked = false;
  bool _blockedByOther = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);

    final currentUserId = context.read<AuthProvider>().user?.id ?? -1;
    _conversationId = context.read<ChatProvider>().conversationId;
    LocalNotifications.activeConversationId = _conversationId;
    final conv =
        widget.conversation ??
        context.read<ConversationsProvider>().byId(_conversationId);
    _conv = conv;
    if (conv != null && !conv.isGroup) {
      _otherUserId = conv.other(currentUserId)?.id;
      _blocked = conv.blocked;
      _blockedByOther = conv.blockedByOther;
    }

    _groupSub = context.read<RealtimeClient>().groupEvents.listen((e) {
      if (e.conversationId == _conversationId &&
          e.type == 'CONVERSATION_DELETED' &&
          mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('This chat was deleted')));
        context.pop();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ChatProvider>().load();
    });
  }

  void _onScroll() {
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 200) {
      context.read<ChatProvider>().loadMore();
    }
  }

  @override
  void dispose() {
    if (LocalNotifications.activeConversationId == _conversationId) {
      LocalNotifications.activeConversationId = null;
    }
    _groupSub?.cancel();
    _scroll.dispose();
    _input.dispose();
    super.dispose();
  }

  void _openDetails(Conversation? conv, bool isGroup, int currentUserId) {
    if (isGroup) {
      if (conv != null) context.push('/groups/${conv.id}/info', extra: conv);
      return;
    }
    final other = conv?.other(currentUserId);
    if (other != null) context.push('/contact', extra: other);
  }

  void _startCall({required bool video}) {
    final otherId = _otherUserId;
    if (otherId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    if (_blocked || _blockedByOther) {
      messenger.showSnackBar(
        const SnackBar(content: Text("You can't call a blocked contact")),
      );
      return;
    }
    final name =
        _conv?.displayName(context.read<AuthProvider>().user?.id ?? -1) ??
        'Call';
    context.read<CallProvider>().startCall(
      conversationId: _conversationId,
      peerId: otherId,
      peerName: name,
      video: video,
    );
  }

  Future<void> _onMenuSelected(String value) async {
    switch (value) {
      case 'block':
        await _setBlocked(true);
        break;
      case 'unblock':
        await _setBlocked(false);
        break;
      case 'delete':
        await _deleteChat();
        break;
    }
  }

  Future<void> _setBlocked(bool block) async {
    final otherId = _otherUserId;
    if (otherId == null) return;
    final name =
        _conv?.displayName(context.read<AuthProvider>().user?.id ?? -1) ??
        'this user';
    if (block) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Block $name?'),
          content: const Text(
            "They won't be able to message you, and you can't message them until you unblock.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Block'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    final repo = context.read<UserRepository>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (block) {
        await repo.block(otherId);
      } else {
        await repo.unblock(otherId);
      }
      if (!mounted) return;
      setState(() => _blocked = block);
      context.read<ConversationsProvider>().load();
      messenger.showSnackBar(
        SnackBar(content: Text(block ? 'Blocked $name' : 'Unblocked $name')),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _onMessageLongPress(Message m, ChatProvider chat) async {
    if (m.deleted) return;
    final canForEveryone = chat.isMine(m) && m.status == MessageStatus.sent;
    final choice = await showDeleteMessageSheet(
      context,
      canDeleteForEveryone: canForEveryone,
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await chat.deleteMessage(
        m,
        forEveryone: choice == DeleteChatChoice.forEveryone,
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _deleteChat() async {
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
    final messenger = ScaffoldMessenger.of(context);
    final conversations = context.read<ConversationsProvider>();
    try {
      await conversations.delete(_conversationId);
      if (!mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('Chat deleted')));
      context.pop();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    await context.read<ChatProvider>().send(text);
  }

  Future<void> _pickImage(ImageSource source) async {
    final x = await ImagePicker().pickImage(source: source, imageQuality: 85);
    if (x == null || !mounted) return;
    await _previewAndSend(x.path, x.name, isImage: true);
  }

  Future<void> _pickFile() async {
    final res = await FilePicker.platform.pickFiles();
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    if (f.path == null || !mounted) return;
    await _previewAndSend(f.path!, f.name, isImage: _looksLikeImage(f.name));
  }

  Future<void> _previewAndSend(
    String path,
    String filename, {
    required bool isImage,
  }) async {
    final caption = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => AttachmentPreviewScreen(
          path: path,
          filename: filename,
          isImage: isImage,
        ),
      ),
    );
    if (caption == null || !mounted) return;
    await context.read<ChatProvider>().sendAttachment(
      path,
      filename: filename,
      caption: caption.isEmpty ? null : caption,
    );
  }

  static bool _looksLikeImage(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    return const {
      'jpg',
      'jpeg',
      'png',
      'gif',
      'webp',
      'bmp',
      'heic',
    }.contains(ext);
  }

  void _showAttachSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Photo'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file_outlined),
              title: const Text('File'),
              onTap: () {
                Navigator.pop(ctx);
                _pickFile();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = context.watch<ChatProvider>();
    final realtime = context.watch<RealtimeClient>();
    final prefs = context.watch<ChatPrefsController>();
    final currentUserId = context.read<AuthProvider>().user?.id ?? -1;
    final conv = _conv;
    final title = conv?.displayName(currentUserId) ?? 'Chat';
    final isGroup = conv?.isGroup ?? false;
    final subtitle = _subtitle(chat, realtime, conv, currentUserId, isGroup);

    final err = chat.error;
    if (err != null && chat.status == LoadStatus.loaded) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(err)));
        context.read<ChatProvider>().clearError();
      });
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Builder(
              builder: (context) {
                final avatarId = conv?.avatarAttachmentId(currentUserId);
                final avatar = AppAvatar(
                  name: title,
                  radius: 18,
                  imageId: avatarId,
                  icon: isGroup ? Icons.groups : null,
                );
                if (avatarId == null) return avatar;
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MediaViewerScreen(
                        attachmentId: avatarId,
                        title: title,
                      ),
                    ),
                  ),
                  child: avatar,
                );
              },
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _openDetails(conv, isGroup, currentUserId),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: subtitle == 'typing…'
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (!isGroup && _otherUserId != null) ...[
            IconButton(
              icon: const Icon(Icons.call),
              tooltip: 'Voice call',
              onPressed: () => _startCall(video: false),
            ),
            IconButton(
              icon: const Icon(Icons.videocam),
              tooltip: 'Video call',
              onPressed: () => _startCall(video: true),
            ),
          ],
          if (isGroup && conv != null)
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: () =>
                  context.push('/groups/${conv.id}/info', extra: conv),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: _onMenuSelected,
            itemBuilder: (_) => [
              if (!isGroup && _otherUserId != null)
                PopupMenuItem(
                  value: _blocked ? 'unblock' : 'block',
                  child: Text(_blocked ? 'Unblock' : 'Block'),
                ),
              const PopupMenuItem(value: 'delete', child: Text('Delete chat')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (realtime.status != RealtimeStatus.connected)
            _ConnBanner(status: realtime.status),
          Expanded(
            child: _Wallpaper(
              path: prefs.wallpaperPath,
              child: _messages(chat, currentUserId, isGroup, prefs.fontScale),
            ),
          ),
          if (_blocked || _blockedByOther)
            _blockedBanner()
          else
            _composer(chat),
        ],
      ),
    );
  }

  String? _subtitle(
    ChatProvider chat,
    RealtimeClient realtime,
    Conversation? conv,
    int currentUserId,
    bool isGroup,
  ) {
    if (chat.typingUsername != null) return 'typing…';
    if (isGroup) {
      return conv != null ? '${conv.participants.length} members' : null;
    }
    final other = conv?.other(currentUserId);
    if (other == null) return null;

    final presence = realtime.presenceOf(other.id);
    if (presence != null) {
      if (presence.isOnline) return 'Online';
      if (presence.lastSeen != null) {
        return 'last seen ${formatListTimestamp(presence.lastSeen!)}';
      }
      return 'Offline';
    }

    if (other.status == UserStatus.online) return 'Online';
    if (other.lastSeen != null) {
      return 'last seen ${formatListTimestamp(other.lastSeen!)}';
    }
    return 'Offline';
  }

  Widget _messages(
    ChatProvider chat,
    int currentUserId,
    bool isGroup,
    double fontScale,
  ) {
    switch (chat.status) {
      case LoadStatus.idle:
      case LoadStatus.loading:
        return const LoadingView();
      case LoadStatus.error:
        return StateView.connectionLost(onRetry: chat.load);
      case LoadStatus.loaded:
        final msgs = chat.messages;
        if (msgs.isEmpty) {
          return Center(
            child: Text(
              'No messages yet. Say hello 👋',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }
        return ListView.builder(
          controller: _scroll,
          reverse: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          itemCount: msgs.length,
          itemBuilder: (_, i) {
            final m = msgs[msgs.length - 1 - i];
            return MessageBubble(
              message: m,
              mine: chat.isMine(m),
              showSender: isGroup,
              showSeen: chat.isReadByOther(m),
              fontScale: fontScale,
              onRetry: () => chat.retry(m),
              onLongPress: () => _onMessageLongPress(m, chat),
            );
          },
        );
    }
  }

  Widget _blockedBanner() {
    final text = _blocked
        ? "You blocked this user. Unblock to send messages."
        : "You can't reply to this conversation.";
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.block, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            if (_blocked) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _setBlocked(false),
                child: const Text('Unblock'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _composer(ChatProvider chat) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            IconButton(
              onPressed: chat.uploading ? null : _showAttachSheet,
              icon: chat.uploading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(
                      Icons.add_circle_outline,
                      color: AppColors.primary,
                    ),
            ),
            Expanded(
              child: TextField(
                controller: _input,
                minLines: 1,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.send,
                onChanged: (v) => context.read<ChatProvider>().onTyping(v),
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  fillColor: AppColors.background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide(color: AppColors.divider),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(48, 48),
              ),
              onPressed: chat.sending ? null : _send,
              icon: chat.sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send, color: Colors.white, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}

class _Wallpaper extends StatelessWidget {
  final String? path;
  final Widget child;
  const _Wallpaper({required this.path, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = path;
    final file = p != null ? File(p) : null;
    if (file == null || !file.existsSync()) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(image: FileImage(file), fit: BoxFit.cover),
      ),
      child: child,
    );
  }
}

class _ConnBanner extends StatelessWidget {
  final RealtimeStatus status;
  const _ConnBanner({required this.status});

  @override
  Widget build(BuildContext context) {
    final connecting = status == RealtimeStatus.connecting;
    return Container(
      width: double.infinity,
      color: connecting ? const Color(0xFFFFF4E5) : const Color(0xFFFDECEC),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: connecting
                ? const CircularProgressIndicator(strokeWidth: 2)
                : const Icon(
                    Icons.cloud_off,
                    size: 12,
                    color: AppColors.danger,
                  ),
          ),
          const SizedBox(width: 8),
          Text(
            connecting ? 'Connecting…' : 'Offline — reconnecting',
            style: TextStyle(
              fontSize: 12,
              color: connecting ? const Color(0xFF8A5A00) : AppColors.danger,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
