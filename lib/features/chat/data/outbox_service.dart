import '../../../core/db/local_store.dart';
import '../../../realtime/realtime_client.dart';
import 'message_repository.dart';

class OutboxService {
  final LocalStore _store;
  final MessageRepository _messages;
  final RealtimeClient _realtime;
  final int? Function() _ownerId;

  OutboxService(this._store, this._messages, this._realtime, this._ownerId);

  bool _flushing = false;

  void start() => _realtime.addListener(_onRealtime);

  void _onRealtime() {
    if (_realtime.isConnected) flush();
  }

  Future<void> flush() async {
    if (_flushing) return;
    final owner = _ownerId();
    if (owner == null) return;
    _flushing = true;
    try {
      final items = await _store.loadOutbox(owner);
      for (final item in items) {
        try {
          await _messages.send(item.conversationId, content: item.content);
          await _store.removeOutbox(item.id);
        } catch (_) {
          break;
        }
      }
    } finally {
      _flushing = false;
    }
  }

  void dispose() => _realtime.removeListener(_onRealtime);
}
