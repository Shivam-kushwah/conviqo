import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/db/local_store.dart';
import '../../../core/models/load_status.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../../realtime/realtime_client.dart';
import '../../../realtime/realtime_events.dart';
import '../../conversations/data/conversation_repository.dart';
import '../../files/data/file_repository.dart';
import '../data/message_repository.dart';
import '../domain/message.dart';

class ChatProvider extends ChangeNotifier {
  final MessageRepository _messages;
  final ConversationRepository _conversations;
  final FileRepository _files;
  final RealtimeClient _realtime;
  final LocalStore _store;
  final int conversationId;
  final int currentUserId;

  StreamSubscription<Message>? _msgSub;
  StreamSubscription<TypingEvent>? _typingSub;
  StreamSubscription<ReadReceipt>? _receiptSub;
  StreamSubscription<MessageDeletedEvent>? _deletedSub;
  Timer? _typingClearTimer;
  Timer? _typingSendTimer;
  bool _typingSent = false;

  ChatProvider({
    required MessageRepository messageRepository,
    required ConversationRepository conversationRepository,
    required FileRepository fileRepository,
    required RealtimeClient realtime,
    required LocalStore localStore,
    required this.conversationId,
    required this.currentUserId,
  }) : _messages = messageRepository,
       _conversations = conversationRepository,
       _files = fileRepository,
       _realtime = realtime,
       _store = localStore {
    _msgSub = _realtime.messages
        .where((m) => m.conversationId == conversationId)
        .listen(_onIncoming);
    _typingSub = _realtime.typing
        .where(
          (t) =>
              t.conversationId == conversationId && t.userId != currentUserId,
        )
        .listen(_onTyping);
    _receiptSub = _realtime.readReceipts
        .where(
          (r) =>
              r.conversationId == conversationId && r.userId != currentUserId,
        )
        .listen(_onReceipt);
    _deletedSub = _realtime.messageDeleted
        .where((e) => e.conversationId == conversationId)
        .listen(_onMessageDeleted);
  }

  LoadStatus _status = LoadStatus.idle;
  String? _error;
  final bool _sending = false;
  bool _uploading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 0;
  String? _typingUsername;
  int _otherLastRead = 0;

  final List<Message> _items = [];

  LoadStatus get status => _status;
  String? get error => _error;
  bool get sending => _sending;
  bool get uploading => _uploading;
  bool get hasMore => _hasMore;
  String? get typingUsername => _typingUsername;
  List<Message> get messages => List.unmodifiable(_items);

  bool isMine(Message m) => m.sender.id == currentUserId;
  bool isReadByOther(Message m) => isMine(m) && _otherLastRead >= m.id;

  Future<void> load() async {
    final cached = await _store.loadMessages(currentUserId, conversationId);
    if (cached.isNotEmpty) {
      _items
        ..clear()
        ..addAll(cached);
      _status = LoadStatus.loaded;
      notifyListeners();
    } else {
      _status = LoadStatus.loading;
      notifyListeners();
    }

    try {
      final page = await _messages.history(conversationId, page: 0, size: 20);
      _items
        ..clear()
        ..addAll(page.content.reversed);
      _page = 0;
      _hasMore = page.hasMore;
      _status = LoadStatus.loaded;
      _markRead();
      _restoreReadState();
      await _store.saveMessages(currentUserId, conversationId, _items);
    } on ApiException catch (e) {
      if (_items.isEmpty) {
        _error = e.message;
        _status = LoadStatus.error;
      }
    }

    final queued = await _store.loadOutboxForConversation(
      currentUserId,
      conversationId,
    );
    for (final q in queued) {
      if (_items.any((m) => m.id == q.tempId)) continue;
      _items.add(
        Message.optimistic(
          tempId: q.tempId,
          conversationId: conversationId,
          sender: User(id: currentUserId, username: '', email: ''),
          content: q.content,
        ),
      );
    }
    notifyListeners();
  }

  Future<void> _restoreReadState() async {
    try {
      final members = await _conversations.members(conversationId);
      int maxRead = 0;
      for (final m in members) {
        if (m.user.id == currentUserId) continue;
        final read = m.lastReadMessageId ?? 0;
        if (read > maxRead) maxRead = read;
      }
      if (maxRead > _otherLastRead) {
        _otherLastRead = maxRead;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore) return;
    _loadingMore = true;
    try {
      final next = await _messages.history(
        conversationId,
        page: _page + 1,
        size: 20,
      );
      _items.insertAll(0, next.content.reversed);
      _page += 1;
      _hasMore = next.hasMore;
      notifyListeners();
    } on ApiException catch (_) {
    } finally {
      _loadingMore = false;
    }
  }

  Future<void> send(String text) async {
    final content = text.trim();
    if (content.isEmpty) return;
    _stopTyping();

    final optimistic = Message.optimistic(
      tempId: -DateTime.now().microsecondsSinceEpoch,
      conversationId: conversationId,
      sender: User(id: currentUserId, username: '', email: ''),
      content: content,
    );
    _items.add(optimistic);
    notifyListeners();
    await _deliver(optimistic);
  }

  Future<void> retry(Message failed) async {
    final idx = _items.indexWhere((m) => m.id == failed.id);
    if (idx == -1) return;
    _items[idx] = failed.copyWith(status: MessageStatus.sending);
    notifyListeners();
    await _deliver(_items[idx]);
  }

  Future<void> _deliver(Message optimistic) async {
    if (_realtime.isConnected) {
      _realtime.sendMessage(conversationId, content: optimistic.content);
      return;
    }
    try {
      final sent = await _messages.send(
        conversationId,
        content: optimistic.content,
      );
      final idx = _items.indexWhere((m) => m.id == optimistic.id);
      if (idx != -1) {
        _items[idx] = sent;
        _store.upsertMessage(currentUserId, sent);
      } else {
        _appendDeduped(sent);
      }
    } on ApiException catch (e) {
      if (e.statusCode == null) {
        await _store.enqueueOutbox(
          currentUserId,
          conversationId: conversationId,
          tempId: optimistic.id,
          content: optimistic.content,
        );
      } else {
        final idx = _items.indexWhere((m) => m.id == optimistic.id);
        if (idx != -1) {
          _items[idx] = _items[idx].copyWith(status: MessageStatus.failed);
        }
        _error = _friendly(e);
      }
    }
    notifyListeners();
  }

  Future<void> sendAttachment(
    String path, {
    String? filename,
    String? caption,
  }) async {
    if (_uploading) return;
    _uploading = true;
    _error = null;
    notifyListeners();
    try {
      final attachment = await _files.upload(path, filename: filename);
      if (_realtime.isConnected) {
        _realtime.sendMessage(
          conversationId,
          content: caption,
          attachmentId: attachment.id,
        );
      } else {
        final sent = await _messages.send(
          conversationId,
          content: caption,
          attachmentId: attachment.id,
        );
        _appendDeduped(sent);
      }
    } on ApiException catch (e) {
      _error = _friendly(e);
    }
    _uploading = false;
    notifyListeners();
  }

  void onTyping(String text) {
    if (!_realtime.isConnected) return;
    if (text.trim().isEmpty) {
      _stopTyping();
      return;
    }
    if (!_typingSent) {
      _typingSent = true;
      _realtime.sendTyping(conversationId, true);
    }
    _typingSendTimer?.cancel();
    _typingSendTimer = Timer(const Duration(seconds: 3), _stopTyping);
  }

  void _stopTyping() {
    _typingSendTimer?.cancel();
    if (_typingSent) {
      _typingSent = false;
      _realtime.sendTyping(conversationId, false);
    }
  }

  void _onIncoming(Message m) {
    if (isMine(m)) {
      final idx = _items.indexWhere(
        (e) => e.isPending && e.sender.id == currentUserId,
      );
      if (idx != -1) _items.removeAt(idx);
    }
    _appendDeduped(m);
    if (!isMine(m)) _markRead();
  }

  void _appendDeduped(Message m) {
    if (_items.any((e) => e.id == m.id)) return;
    _items.add(m);
    _store.upsertMessage(currentUserId, m);
    notifyListeners();
  }

  String _friendly(ApiException e) => e.isRateLimited
      ? "You're sending too fast — slow down a moment."
      : e.message;

  void clearError() => _error = null;

  void _onTyping(TypingEvent t) {
    _typingClearTimer?.cancel();
    if (t.typing) {
      _typingUsername = t.username;
      _typingClearTimer = Timer(const Duration(seconds: 5), () {
        _typingUsername = null;
        notifyListeners();
      });
    } else {
      _typingUsername = null;
    }
    notifyListeners();
  }

  void _onReceipt(ReadReceipt r) {
    if (r.lastReadMessageId > _otherLastRead) {
      _otherLastRead = r.lastReadMessageId;
      notifyListeners();
    }
  }

  void _onMessageDeleted(MessageDeletedEvent e) {
    final idx = _items.indexWhere((m) => m.id == e.messageId);
    if (idx == -1) return;
    _items[idx] = _items[idx].copyWith(deleted: true);
    _store.upsertMessage(currentUserId, _items[idx]);
    notifyListeners();
  }

  Future<void> deleteMessage(
    Message message, {
    required bool forEveryone,
  }) async {
    if (message.id < 0) {
      _items.removeWhere((m) => m.id == message.id);
      notifyListeners();
      return;
    }
    await _messages.delete(
      conversationId,
      message.id,
      forEveryone: forEveryone,
    );
    final idx = _items.indexWhere((m) => m.id == message.id);
    if (idx == -1) return;
    if (forEveryone) {
      _items[idx] = _items[idx].copyWith(deleted: true);
      _store.upsertMessage(currentUserId, _items[idx]);
    } else {
      _items.removeAt(idx);
      _store.removeMessage(currentUserId, message.id);
    }
    notifyListeners();
  }

  void _markRead() {
    if (_realtime.isConnected) {
      _realtime.markRead(conversationId);
    } else {
      _conversations.markRead(conversationId).ignore();
    }
  }

  @override
  void dispose() {
    _stopTyping();
    _msgSub?.cancel();
    _typingSub?.cancel();
    _receiptSub?.cancel();
    _deletedSub?.cancel();
    _typingClearTimer?.cancel();
    _typingSendTimer?.cancel();
    super.dispose();
  }
}
