import 'package:flutter/foundation.dart';

import '../../../core/models/load_status.dart';
import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../../conversations/data/conversation_repository.dart';
import '../../conversations/domain/conversation.dart';
import '../data/user_repository.dart';

enum PeopleFilter { all, online }

class PeopleProvider extends ChangeNotifier {
  final UserRepository _users;
  final ConversationRepository _conversations;

  PeopleProvider(this._users, this._conversations);

  LoadStatus _status = LoadStatus.idle;
  String? _error;
  List<User> _results = const [];
  String _query = '';
  PeopleFilter _filter = PeopleFilter.all;

  LoadStatus get status => _status;
  String? get error => _error;
  List<User> get results => _results;
  String get query => _query;
  PeopleFilter get filter => _filter;

  List<User> get visibleResults {
    if (_filter == PeopleFilter.online) {
      return _results.where((u) => u.status == UserStatus.online).toList();
    }
    return _results;
  }

  void setFilter(PeopleFilter f) {
    if (_filter == f) return;
    _filter = f;
    notifyListeners();
  }

  Future<void> search(String query) async {
    _query = query;
    if (query.trim().isEmpty) {
      _results = const [];
      _status = LoadStatus.idle;
      notifyListeners();
      return;
    }
    _status = LoadStatus.loading;
    notifyListeners();
    try {
      _results = await _users.search(query.trim());
      _status = LoadStatus.loaded;
    } on ApiException catch (e) {
      _results = const [];
      _error = e.message;
      _status = LoadStatus.error;
    }
    notifyListeners();
  }

  Future<Conversation> startConversation(int userId) =>
      _conversations.createPrivate(userId);
}
