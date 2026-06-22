import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/call/domain/call_log.dart';
import '../../features/chat/domain/message.dart';
import '../../features/conversations/domain/conversation.dart';

class LocalStore {
  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, 'conviqo_cache.db'),
      version: 3,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(_outboxDdl);
    }
    if (oldVersion < 3) {
      await db.execute(_pinnedDdl);
    }
  }

  static const String _outboxDdl = '''
    CREATE TABLE outbox (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      owner_id INTEGER NOT NULL,
      conversation_id INTEGER NOT NULL,
      temp_id INTEGER NOT NULL,
      content TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )
  ''';

  static const String _pinnedDdl = '''
    CREATE TABLE pinned (
      owner_id INTEGER NOT NULL,
      conversation_id INTEGER NOT NULL,
      pinned_at INTEGER NOT NULL,
      PRIMARY KEY (owner_id, conversation_id)
    )
  ''';

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE conversations (
        id INTEGER NOT NULL,
        owner_id INTEGER NOT NULL,
        last_activity INTEGER NOT NULL,
        json TEXT NOT NULL,
        PRIMARY KEY (id, owner_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_conv_owner ON conversations(owner_id, last_activity)',
    );

    await db.execute('''
      CREATE TABLE messages (
        id INTEGER NOT NULL,
        owner_id INTEGER NOT NULL,
        conversation_id INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        json TEXT NOT NULL,
        PRIMARY KEY (id, owner_id)
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_msg_conv ON messages(owner_id, conversation_id, created_at)',
    );

    await db.execute('''
      CREATE TABLE call_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_id INTEGER NOT NULL,
        peer_id INTEGER,
        conversation_id INTEGER,
        peer_name TEXT NOT NULL,
        direction TEXT NOT NULL,
        video INTEGER NOT NULL,
        status TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        duration_sec INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_call_owner ON call_logs(owner_id, started_at)',
    );

    await db.execute(_outboxDdl);
    await db.execute(_pinnedDdl);
  }

  Future<void> saveConversations(int ownerId, List<Conversation> items) async {
    final db = await _database;
    final batch = db.batch();
    batch.delete('conversations', where: 'owner_id = ?', whereArgs: [ownerId]);
    for (final c in items) {
      batch.insert(
        'conversations',
        _convRow(ownerId, c),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> upsertConversation(int ownerId, Conversation c) async {
    final db = await _database;
    await db.insert(
      'conversations',
      _convRow(ownerId, c),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeConversation(int ownerId, int conversationId) async {
    final db = await _database;
    await db.delete(
      'conversations',
      where: 'owner_id = ? AND id = ?',
      whereArgs: [ownerId, conversationId],
    );
  }

  Future<List<Conversation>> loadConversations(int ownerId) async {
    final db = await _database;
    final rows = await db.query(
      'conversations',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'last_activity DESC',
    );
    return rows
        .map(
          (r) => Conversation.fromJson(
            jsonDecode(r['json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  Map<String, Object?> _convRow(int ownerId, Conversation c) => {
    'id': c.id,
    'owner_id': ownerId,
    'last_activity':
        (c.lastMessage?.createdAt ?? DateTime.now()).millisecondsSinceEpoch,
    'json': jsonEncode(c.toJson()),
  };

  Future<void> saveMessages(
    int ownerId,
    int conversationId,
    List<Message> items,
  ) async {
    final db = await _database;
    final batch = db.batch();
    for (final m in items) {
      if (m.id < 0) continue;
      batch.insert(
        'messages',
        _msgRow(ownerId, m),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> upsertMessage(int ownerId, Message m) async {
    if (m.id < 0) return;
    final db = await _database;
    await db.insert(
      'messages',
      _msgRow(ownerId, m),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeMessage(int ownerId, int messageId) async {
    final db = await _database;
    await db.delete(
      'messages',
      where: 'owner_id = ? AND id = ?',
      whereArgs: [ownerId, messageId],
    );
  }

  Future<List<Message>> loadMessages(
    int ownerId,
    int conversationId, {
    int limit = 50,
  }) async {
    final db = await _database;
    final rows = await db.query(
      'messages',
      where: 'owner_id = ? AND conversation_id = ?',
      whereArgs: [ownerId, conversationId],
      orderBy: 'created_at DESC',
      limit: limit,
    );
    final msgs = rows
        .map(
          (r) => Message.fromJson(
            jsonDecode(r['json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
    return msgs.reversed.toList();
  }

  Map<String, Object?> _msgRow(int ownerId, Message m) => {
    'id': m.id,
    'owner_id': ownerId,
    'conversation_id': m.conversationId,
    'created_at': m.createdAt.millisecondsSinceEpoch,
    'json': jsonEncode(m.toJson()),
  };

  Future<void> addCallLog(int ownerId, CallLog log) async {
    final db = await _database;
    await db.insert('call_logs', log.toMap(ownerId));
  }

  Future<List<CallLog>> loadCallLogs(int ownerId) async {
    final db = await _database;
    final rows = await db.query(
      'call_logs',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'started_at DESC',
    );
    return rows.map(CallLog.fromMap).toList();
  }

  Future<void> clearCallLogs(int ownerId) async {
    final db = await _database;
    await db.delete('call_logs', where: 'owner_id = ?', whereArgs: [ownerId]);
  }

  Future<void> enqueueOutbox(
    int ownerId, {
    required int conversationId,
    required int tempId,
    required String content,
  }) async {
    final db = await _database;
    await db.insert('outbox', {
      'owner_id': ownerId,
      'conversation_id': conversationId,
      'temp_id': tempId,
      'content': content,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<OutboxMessage>> loadOutbox(int ownerId) async {
    final db = await _database;
    final rows = await db.query(
      'outbox',
      where: 'owner_id = ?',
      whereArgs: [ownerId],
      orderBy: 'created_at ASC',
    );
    return rows.map(OutboxMessage.fromMap).toList();
  }

  Future<List<OutboxMessage>> loadOutboxForConversation(
    int ownerId,
    int conversationId,
  ) async {
    final db = await _database;
    final rows = await db.query(
      'outbox',
      where: 'owner_id = ? AND conversation_id = ?',
      whereArgs: [ownerId, conversationId],
      orderBy: 'created_at ASC',
    );
    return rows.map(OutboxMessage.fromMap).toList();
  }

  Future<void> removeOutbox(int rowId) async {
    final db = await _database;
    await db.delete('outbox', where: 'id = ?', whereArgs: [rowId]);
  }

  Future<Set<int>> loadPinned(int ownerId) async {
    final db = await _database;
    final rows = await db.query(
      'pinned',
      columns: ['conversation_id'],
      where: 'owner_id = ?',
      whereArgs: [ownerId],
    );
    return rows.map((r) => r['conversation_id'] as int).toSet();
  }

  Future<void> setPinned(int ownerId, int conversationId, bool pinned) async {
    final db = await _database;
    if (pinned) {
      await db.insert('pinned', {
        'owner_id': ownerId,
        'conversation_id': conversationId,
        'pinned_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } else {
      await db.delete(
        'pinned',
        where: 'owner_id = ? AND conversation_id = ?',
        whereArgs: [ownerId, conversationId],
      );
    }
  }

  Future<void> clearAll() async {
    final db = await _database;
    final batch = db.batch();
    batch.delete('conversations');
    batch.delete('messages');
    batch.delete('call_logs');
    batch.delete('outbox');
    batch.delete('pinned');
    await batch.commit(noResult: true);
  }
}

class OutboxMessage {
  final int id;
  final int conversationId;
  final int tempId;
  final String content;

  const OutboxMessage({
    required this.id,
    required this.conversationId,
    required this.tempId,
    required this.content,
  });

  factory OutboxMessage.fromMap(Map<String, Object?> m) => OutboxMessage(
    id: m['id'] as int,
    conversationId: m['conversation_id'] as int,
    tempId: m['temp_id'] as int,
    content: m['content'] as String,
  );
}
