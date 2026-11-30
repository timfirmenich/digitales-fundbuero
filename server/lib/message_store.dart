import 'package:fundbuero_shared/chat_message.dart';
import 'package:fundbuero_shared/user_account.dart';
import 'package:sqlite3/sqlite3.dart';
import 'api_error.dart';

class MessageStore {
  MessageStore(this.database);
  final Database database;
  static const _select = '''
    SELECT m.*, u.display_name AS sender_name
    FROM chat_messages m JOIN users u ON u.id = m.sender_id
  ''';

  void _requireParticipant(int claimId, UserAccount actor) {
    final rows = database.select(
      '''
      SELECT c.status, c.claimant_id, i.created_by FROM claims c
      JOIN items i ON i.id = c.item_id WHERE c.id = ?
    ''',
      [claimId],
    );
    if (rows.isEmpty ||
        rows.first['created_by'] == null ||
        (rows.first['claimant_id'] != actor.id &&
            rows.first['created_by'] != actor.id)) {
      throw const ApiError(404, 'Chat nicht gefunden oder keine Berechtigung.');
    }
    if (rows.first['status'] != 'accepted') {
      throw const ApiError(
        409,
        'Der Chat ist erst nach Annahme des Besitzanspruchs verfügbar.',
      );
    }
  }

  List<ChatMessage> list(int claimId, UserAccount actor, {int after = 0}) {
    _requireParticipant(claimId, actor);
    return database
        .select(
          '$_select WHERE m.claim_id = ? AND m.id > ? ORDER BY m.id LIMIT 100',
          [claimId, after],
        )
        .map(_fromRow)
        .toList();
  }

  ChatMessage send(int claimId, UserAccount actor, String text, DateTime now) {
    database.execute('BEGIN IMMEDIATE');
    try {
      _requireParticipant(claimId, actor);
      database.execute(
        'INSERT INTO chat_messages(claim_id, sender_id, text, created_at) VALUES (?, ?, ?, ?)',
        [claimId, actor.id, text, now.toUtc().toIso8601String()],
      );
      final message = _fromRow(
        database.select('$_select WHERE m.id = ?', [
          database.lastInsertRowId,
        ]).first,
      );
      database.execute('COMMIT');
      return message;
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  ChatMessage _fromRow(Row row) => ChatMessage(
    id: row['id'] as int,
    claimId: row['claim_id'] as int,
    senderId: row['sender_id'] as int,
    senderName: row['sender_name'] as String,
    text: row['text'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
  );
}
