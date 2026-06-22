import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';

import '../core/config/app_config.dart';
import '../core/storage/token_storage.dart';
import '../features/chat/domain/message.dart';
import 'realtime_events.dart';

enum RealtimeStatus { disconnected, connecting, connected }

class RealtimeClient extends ChangeNotifier {
  final TokenStorage _tokens;

  RealtimeClient(this._tokens);

  StompClient? _client;
  Timer? _reconnectTimer;
  bool _manualDisconnect = false;
  bool _disposed = false;

  RealtimeStatus _status = RealtimeStatus.disconnected;
  RealtimeStatus get status => _status;
  bool get isConnected => _status == RealtimeStatus.connected;

  final _messages = StreamController<Message>.broadcast();
  final _typing = StreamController<TypingEvent>.broadcast();
  final _readReceipts = StreamController<ReadReceipt>.broadcast();
  final _groupEvents = StreamController<GroupEvent>.broadcast();
  final _messageDeleted = StreamController<MessageDeletedEvent>.broadcast();
  final _callSignals = StreamController<CallSignal>.broadcast();
  final _errors = StreamController<WsError>.broadcast();

  Stream<Message> get messages => _messages.stream;
  Stream<TypingEvent> get typing => _typing.stream;
  Stream<ReadReceipt> get readReceipts => _readReceipts.stream;
  Stream<GroupEvent> get groupEvents => _groupEvents.stream;
  Stream<MessageDeletedEvent> get messageDeleted => _messageDeleted.stream;
  Stream<CallSignal> get callSignals => _callSignals.stream;
  Stream<WsError> get errors => _errors.stream;

  final Map<int, PresenceEvent> _presence = {};
  PresenceEvent? presenceOf(int userId) => _presence[userId];

  Future<void> connect() async {
    _manualDisconnect = false;
    if (_client != null || _disposed) return;
    final token = await _tokens.accessToken;
    if (token == null) return;

    _setStatus(RealtimeStatus.connecting);
    debugPrint('[realtime] connecting to ${AppConfig.wsUrl}');
    final client = StompClient(
      config: StompConfig(
        url: '${AppConfig.wsUrl}?token=$token',
        onConnect: _onConnect,
        onWebSocketError: (e) {
          debugPrint('[realtime] websocket error: $e');
          _onDrop();
        },
        onStompError: (f) {
          debugPrint('[realtime] STOMP error: ${f.body}');
          _errors.add(WsError('', f.body ?? 'STOMP error'));
        },
        onDisconnect: (_) {
          debugPrint('[realtime] disconnected');
          _onDrop();
        },
        reconnectDelay: Duration.zero,
        heartbeatIncoming: const Duration(seconds: 4),
        heartbeatOutgoing: const Duration(seconds: 4),
        connectionTimeout: const Duration(seconds: 10),
      ),
    );
    _client = client;
    client.activate();
  }

  void disconnect() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _client?.deactivate();
    _client = null;
    _presence.clear();
    _setStatus(RealtimeStatus.disconnected);
  }

  void _onConnect(StompFrame _) {
    debugPrint('[realtime] connected ✓');
    _setStatus(RealtimeStatus.connected);
    final c = _client;
    if (c == null) return;

    c.subscribe(
      destination: '/user/queue/messages',
      callback: (f) => _emit(_messages, f, Message.fromJson),
    );
    c.subscribe(
      destination: '/user/queue/typing',
      callback: (f) => _emit(_typing, f, TypingEvent.fromJson),
    );
    c.subscribe(
      destination: '/user/queue/read-receipts',
      callback: (f) {
        _logReceipt(f);
        _emit(_readReceipts, f, ReadReceipt.fromJson);
      },
    );
    c.subscribe(
      destination: '/user/queue/group-events',
      callback: (f) => _emit(_groupEvents, f, GroupEvent.fromJson),
    );
    c.subscribe(
      destination: '/user/queue/message-deleted',
      callback: (f) => _emit(_messageDeleted, f, MessageDeletedEvent.fromJson),
    );
    c.subscribe(
      destination: '/user/queue/call',
      callback: (f) => _emit(_callSignals, f, CallSignal.fromJson),
    );
    c.subscribe(
      destination: '/user/queue/errors',
      callback: (f) => _emit(_errors, f, WsError.fromJson),
    );
    c.subscribe(
      destination: '/user/queue/presence',
      callback: (f) {
        final json = _decode(f);
        if (json == null) return;
        final ev = PresenceEvent.fromJson(json);
        _presence[ev.userId] = ev;
        notifyListeners();
      },
    );
  }

  void _logReceipt(StompFrame f) =>
      debugPrint('[realtime] read-receipt: ${f.body}');

  void _onDrop() {
    _client = null;
    if (_status != RealtimeStatus.disconnected) {
      _setStatus(RealtimeStatus.disconnected);
    }
    if (_manualDisconnect || _disposed) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 4), connect);
  }

  void sendMessage(int conversationId, {String? content, int? attachmentId}) {
    _client?.send(
      destination: '/app/chat.sendMessage/$conversationId',
      body: jsonEncode({
        if (content != null) 'content': content,
        if (attachmentId != null) 'attachmentId': attachmentId,
      }),
    );
  }

  void markRead(int conversationId) {
    _client?.send(destination: '/app/chat.markRead/$conversationId', body: '');
  }

  void sendTyping(int conversationId, bool typing) {
    _client?.send(
      destination: '/app/chat.typing/$conversationId',
      body: jsonEncode({'typing': typing}),
    );
  }

  void sendCallSignal(int conversationId, Map<String, dynamic> body) {
    _client?.send(
      destination: '/app/call.signal/$conversationId',
      body: jsonEncode(body),
    );
  }

  Map<String, dynamic>? _decode(StompFrame f) {
    if (f.body == null || f.body!.isEmpty) return null;
    try {
      return jsonDecode(f.body!) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  void _emit<T>(
    StreamController<T> ctrl,
    StompFrame f,
    T Function(Map<String, dynamic>) parse,
  ) {
    final json = _decode(f);
    if (json == null) return;
    try {
      ctrl.add(parse(json));
    } catch (_) {}
  }

  void _setStatus(RealtimeStatus s) {
    if (_status == s) return;
    _status = s;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnectTimer?.cancel();
    _client?.deactivate();
    _messages.close();
    _typing.close();
    _readReceipts.close();
    _groupEvents.close();
    _messageDeleted.close();
    _callSignals.close();
    _errors.close();
    super.dispose();
  }
}
