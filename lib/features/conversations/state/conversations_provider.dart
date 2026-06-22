import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/db/local_store.dart';
import '../../../core/models/load_status.dart';
import '../../../core/network/api_exception.dart';
import '../../../realtime/realtime_client.dart';
import '../../../realtime/realtime_events.dart';
import '../../chat/domain/message.dart';
import '../../notifications/local_notifications.dart';
import '../data/conversation_repository.dart';
import '../domain/conversation.dart';

enum ConversationFilter { all, unread, groups, pinned }

class ConversationsProvider extends ChangeNotifier {
  final ConversationRepository _repo;
  final RealtimeClient _realtime;
  final LocalStore _store;

  StreamSubscription<Message>? _messageSub;
  StreamSubscription<GroupEvent>? _groupSub;
  int? _currentUserId;

  ConversationsProvider(this._repo, this._realtime, this._store) {
    _messageSub = _realtime.messages.listen(_onIncomingMessage);
    _groupSub = _realtime.groupEvents.listen(_onGroupEvent);
  }

  void _onGroupEvent(GroupEvent e) {
    if (e.type == 'CONVERSATION_DELETED') {
      removeLocally(e.conversationId);
      return;
    }
    load();
  }

  void removeLocally(int conversationId) {
    final before = _all.length;
    _all = _all.where((c) => c.id != conversationId).toList();
    final owner = _currentUserId;
    if (owner != null) _store.removeConversation(owner, conversationId);
    if (_all.length != before) notifyListeners();
  }

  Future<void> delete(int conversationId, {bool forEveryone = false}) async {
    await _repo.deleteConversation(conversationId, forEveryone: forEveryone);
    removeLocally(conversationId);
  }

  LoadStatus _status = LoadStatus.idle;
  String? _error;
  List<Conversation> _all = [];
  ConversationFilter _filter = ConversationFilter.all;
  Set<int> _pinned = {};
  bool _pinnedLoaded = false;

  LoadStatus get status => _status;
  String? get error => _error;
  ConversationFilter get filter => _filter;

  void setCurrentUser(int? id) {
    if (id == _currentUserId) return;
    _currentUserId = id;
    _pinned = {};
    _pinnedLoaded = false;
  }

  bool isPinned(int conversationId) => _pinned.contains(conversationId);

  Conversation? byId(int id) {
    for (final c in _all) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Conversation> _pinnedFirst(Iterable<Conversation> items) {
    final pinned = <Conversation>[];
    final others = <Conversation>[];
    for (final c in items) {
      (_pinned.contains(c.id) ? pinned : others).add(c);
    }
    return [...pinned, ...others];
  }

  List<Conversation> get visible {
    switch (_filter) {
      case ConversationFilter.unread:
        return _pinnedFirst(_all.where((c) => c.unreadCount > 0));
      case ConversationFilter.groups:
        return _pinnedFirst(_all.where((c) => c.isGroup));
      case ConversationFilter.pinned:
        return _all.where((c) => _pinned.contains(c.id)).toList();
      case ConversationFilter.all:
        return _pinnedFirst(_all);
    }
  }

  bool get isEmpty => _all.isEmpty;

  Future<void> togglePin(int conversationId) async {
    final owner = _currentUserId;
    final nowPinned = !_pinned.contains(conversationId);
    if (nowPinned) {
      _pinned.add(conversationId);
    } else {
      _pinned.remove(conversationId);
    }
    notifyListeners();
    if (owner != null) {
      await _store.setPinned(owner, conversationId, nowPinned);
    }
  }

  Future<void> load() async {
    final owner = _currentUserId;
    if (!_pinnedLoaded && owner != null) {
      _pinned = await _store.loadPinned(owner);
      _pinnedLoaded = true;
    }
    if (_all.isEmpty && owner != null) {
      final cached = await _store.loadConversations(owner);
      if (cached.isNotEmpty) {
        _all = cached;
        _status = LoadStatus.loaded;
        notifyListeners();
      }
    }
    if (_all.isEmpty) {
      _status = LoadStatus.loading;
      notifyListeners();
    }
    try {
      _all = await _repo.list();
      _status = LoadStatus.loaded;
      if (owner != null) await _store.saveConversations(owner, _all);
    } on ApiException catch (e) {
      if (_all.isEmpty) {
        _error = e.message;
        _status = LoadStatus.error;
      }
    }
    notifyListeners();
  }

  void setFilter(ConversationFilter f) {
    if (_filter == f) return;
    _filter = f;
    notifyListeners();
  }

  void markReadLocally(int conversationId) {
    Conversation? changed;
    _all = _all.map((c) {
      if (c.id != conversationId) return c;
      changed = c.copyWith(unreadCount: 0);
      return changed!;
    }).toList();
    final owner = _currentUserId;
    if (changed != null && owner != null) {
      _store.upsertConversation(owner, changed!);
    }
    notifyListeners();
  }

  void _onIncomingMessage(Message m) {
    final mine = _currentUserId != null && m.sender.id == _currentUserId;
    final idx = _all.indexWhere((c) => c.id == m.conversationId);
    if (idx == -1) {
      if (!mine) _notify(m, null);
      load();
      return;
    }
    final conv = _all[idx];
    if (!mine) _notify(m, conv);
    final updated = conv.copyWith(
      lastMessage: m,
      unreadCount: mine ? conv.unreadCount : conv.unreadCount + 1,
    );
    _all
      ..removeAt(idx)
      ..insert(0, updated);
    final owner = _currentUserId;
    if (owner != null) _store.upsertConversation(owner, updated);
    notifyListeners();
  }

  void _notify(Message m, Conversation? conv) {
    if (LocalNotifications.activeConversationId == m.conversationId) return;

    final senderName = m.sender.username.isNotEmpty
        ? m.sender.username
        : 'New message';
    final preview = _preview(m);
    final isGroup = conv?.isGroup ?? false;
    final title = isGroup ? (conv!.name ?? 'Group') : senderName;
    final body = isGroup ? '$senderName: $preview' : preview;

    LocalNotifications.instance.show(
      conversationId: m.conversationId,
      title: title,
      body: body,
    );
  }

  String _preview(Message m) {
    if (m.content.trim().isNotEmpty) return m.content.trim();
    switch (m.type) {
      case MessageType.image:
        return '📷 Photo';
      case MessageType.file:
        return '📎 ${m.attachment?.name ?? 'File'}';
      default:
        return 'New message';
    }
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _groupSub?.cancel();
    super.dispose();
  }
}
