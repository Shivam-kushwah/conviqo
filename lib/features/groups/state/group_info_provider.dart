import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/models/load_status.dart';
import '../../../core/network/api_exception.dart';
import '../../../realtime/realtime_client.dart';
import '../../../realtime/realtime_events.dart';
import '../../conversations/data/conversation_repository.dart';
import '../../conversations/domain/member.dart';

class GroupInfoProvider extends ChangeNotifier {
  final ConversationRepository _repo;
  final int conversationId;
  final int currentUserId;
  StreamSubscription<GroupEvent>? _eventSub;

  GroupInfoProvider({
    required ConversationRepository repository,
    required RealtimeClient realtime,
    required this.conversationId,
    required this.currentUserId,
  }) : _repo = repository {
    _eventSub = realtime.groupEvents
        .where((e) => e.conversationId == conversationId)
        .listen((_) => load());
  }

  LoadStatus _status = LoadStatus.idle;
  String? _error;
  bool _busy = false;
  List<Member> _members = const [];

  LoadStatus get status => _status;
  String? get error => _error;
  bool get busy => _busy;
  List<Member> get members => _members;

  bool get amAdmin =>
      _members.any((m) => m.user.id == currentUserId && m.isAdmin);

  Future<void> load() async {
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      _members = await _repo.members(conversationId);
      _status = LoadStatus.loaded;
    } on ApiException catch (e) {
      _error = e.message;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<bool> addMembers(List<int> userIds) =>
      _run(() => _repo.addMembers(conversationId, userIds));

  Future<bool> removeMember(int userId) =>
      _run(() => _repo.removeMember(conversationId, userId));

  Future<bool> changeRole(int userId, MemberRole role) =>
      _run(() => _repo.changeRole(conversationId, userId, role));

  Future<bool> rename(String name) =>
      _run(() => _repo.rename(conversationId, name));

  Future<bool> setIcon(int attachmentId) =>
      _run(() => _repo.setIcon(conversationId, attachmentId));

  Future<bool> leave() async {
    _busy = true;
    notifyListeners();
    try {
      await _repo.leave(conversationId);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    _busy = true;
    _error = null;
    notifyListeners();
    var ok = false;
    try {
      await action();
      ok = true;
    } on ApiException catch (e) {
      _error = e.message;
    }
    _busy = false;
    notifyListeners();
    if (ok) await load();
    return ok;
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    super.dispose();
  }
}
