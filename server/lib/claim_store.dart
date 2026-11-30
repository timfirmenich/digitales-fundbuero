import 'package:fundbuero_shared/ownership_claim.dart';
import 'package:fundbuero_shared/user_account.dart';
import 'package:sqlite3/sqlite3.dart';
import 'api_error.dart';

class ClaimStore {
  ClaimStore(this.database);
  final Database database;

  static const _select = '''
    SELECT c.*, i.title AS item_title, i.created_by AS creator_id, i.returned_at,
      u.display_name AS claimant_name, r.display_name AS reviewer_name,
      creator.display_name AS creator_name
    FROM claims c JOIN items i ON i.id = c.item_id
    JOIN users u ON u.id = c.claimant_id
    LEFT JOIN users r ON r.id = c.reviewed_by
    LEFT JOIN users creator ON creator.id = i.created_by
  ''';

  List<OwnershipClaim> list(UserAccount actor, {required bool received}) {
    final filter = received
        ? (actor.isAdmin ? '1 = 1' : 'i.created_by = ?')
        : 'c.claimant_id = ?';
    return database
        .select(
          '$_select WHERE $filter ORDER BY c.id DESC',
          received && actor.isAdmin ? [] : [actor.id],
        )
        .map((row) => _fromRow(row, actor))
        .toList();
  }

  OwnershipClaim create(
    int itemId,
    UserAccount actor,
    String message,
    DateTime now,
  ) {
    database.execute('BEGIN IMMEDIATE');
    try {
      final items = database.select(
        'SELECT created_by FROM items WHERE id = ?',
        [itemId],
      );
      if (items.isEmpty) throw const ApiError(404, 'Fundstück nicht gefunden.');
      if (items.first['created_by'] == actor.id) {
        throw const ApiError(
          409,
          'Für dein eigenes Fundstück kannst du keinen Besitzanspruch stellen.',
        );
      }
      if (database.select(
        "SELECT id FROM claims WHERE item_id = ? AND status = 'accepted'",
        [itemId],
      ).isNotEmpty) {
        throw const ApiError(
          409,
          'Für dieses Fundstück wurde bereits ein Anspruch angenommen.',
        );
      }
      if (database.select(
        'SELECT id FROM claims WHERE item_id = ? AND claimant_id = ?',
        [itemId, actor.id],
      ).isNotEmpty) {
        throw const ApiError(
          409,
          'Du hast für dieses Fundstück bereits einen Besitzanspruch gestellt.',
        );
      }
      database.execute(
        'INSERT INTO claims(item_id, claimant_id, message, created_at) VALUES (?, ?, ?, ?)',
        [itemId, actor.id, message, now.toUtc().toIso8601String()],
      );
      final row = database.select('$_select WHERE c.id = ?', [
        database.lastInsertRowId,
      ]).first;
      database.execute('COMMIT');
      return _fromRow(row, actor);
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  OwnershipClaim review(
    int id,
    UserAccount actor,
    ClaimStatus status,
    String? reply,
    DateTime now,
  ) {
    database.execute('BEGIN IMMEDIATE');
    try {
      final rows = database.select('$_select WHERE c.id = ?', [id]);
      // Do not reveal other members' private requests through guessed IDs.
      if (rows.isEmpty ||
          (!actor.isAdmin && rows.first['creator_id'] != actor.id)) {
        throw const ApiError(
          404,
          'Anfrage nicht gefunden oder keine Berechtigung.',
        );
      }
      final current = rows.first;
      if (current['status'] != 'pending') {
        throw const ApiError(
          409,
          'Diese Anfrage wurde bereits bearbeitet. Bitte die Übersicht aktualisieren.',
        );
      }
      final timestamp = now.toUtc().toIso8601String();
      database.execute(
        'UPDATE claims SET status = ?, reply = ?, reviewed_at = ?, reviewed_by = ? WHERE id = ?',
        [status.name, reply, timestamp, actor.id, id],
      );
      if (status == ClaimStatus.accepted) {
        database.execute(
          "UPDATE claims SET status = 'rejected', reply = ?, reviewed_at = ?, reviewed_by = ? WHERE item_id = ? AND id != ? AND status = 'pending'",
          [
            'Für dieses Fundstück wurde ein anderer Anspruch angenommen.',
            timestamp,
            actor.id,
            current['item_id'],
            id,
          ],
        );
      }
      final result = _fromRow(
        database.select('$_select WHERE c.id = ?', [id]).first,
        actor,
      );
      database.execute('COMMIT');
      return result;
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  OwnershipClaim _fromRow(Row row, UserAccount actor) => OwnershipClaim(
    id: row['id'] as int,
    itemId: row['item_id'] as int,
    itemTitle: row['item_title'] as String,
    claimantId: row['claimant_id'] as int,
    claimantName: row['claimant_name'] as String,
    message: row['message'] as String,
    status: ClaimStatus.values.byName(row['status'] as String),
    createdAt: DateTime.parse(row['created_at'] as String),
    canReview: actor.isAdmin || row['creator_id'] == actor.id,
    reply: row['reply'] as String?,
    reviewedAt: row['reviewed_at'] == null
        ? null
        : DateTime.parse(row['reviewed_at'] as String),
    reviewerName: row['reviewer_name'] as String?,
    returnedAt: row['returned_at'] == null
        ? null
        : DateTime.parse(row['returned_at'] as String),
    canConfirmReturn:
        row['status'] == 'accepted' &&
        row['returned_at'] == null &&
        (actor.isAdmin || row['creator_id'] == actor.id),
    creatorId: row['creator_id'] as int?,
    creatorName: row['creator_name'] as String?,
    canChat:
        row['status'] == 'accepted' &&
        row['creator_id'] != null &&
        (row['creator_id'] == actor.id || row['claimant_id'] == actor.id),
  );
}
