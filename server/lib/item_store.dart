import 'dart:typed_data';
import 'package:fundbuero_shared/fund_item.dart';
import 'package:sqlite3/sqlite3.dart';
import 'database_schema.dart';
import 'api_error.dart';

class ItemStore {
  ItemStore(String path) : database = openFundbueroDatabase(path);

  final Database database;
  static const _select = '''
    SELECT i.id, i.title, i.description, i.location, i.found_on, i.category,
      i.created_by, i.returned_at, i.photo IS NOT NULL AS has_photo, u.display_name AS creator_name,
      owner.display_name AS owner_name,
      EXISTS(SELECT 1 FROM claims c WHERE c.item_id = i.id AND c.status = 'accepted') AS is_assigned
    FROM items i LEFT JOIN users u ON u.id = i.created_by
    LEFT JOIN claims accepted ON accepted.item_id = i.id AND accepted.status = 'accepted'
    LEFT JOIN users owner ON owner.id = accepted.claimant_id
  ''';

  List<FundItem> list({bool archived = false, int? createdBy}) {
    if (createdBy != null) {
      return database
          .select('$_select WHERE i.created_by = ? ORDER BY i.id DESC', [
            createdBy,
          ])
          .map(_fromRow)
          .toList();
    }
    return database
        .select(
          "$_select WHERE EXISTS(SELECT 1 FROM claims c WHERE c.item_id = i.id AND c.status = 'accepted') = ? ORDER BY i.id DESC",
          [archived ? 1 : 0],
        )
        .map(_fromRow)
        .toList();
  }

  FundItem? find(int id) {
    final rows = database.select('$_select WHERE i.id = ?', [id]);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  Uint8List? photo(int id) {
    final rows = database.select('SELECT photo FROM items WHERE id = ?', [id]);
    return rows.isEmpty ? null : rows.first['photo'] as Uint8List?;
  }

  bool delete(int id) {
    database.execute('DELETE FROM items WHERE id = ?', [id]);
    return database.updatedRows > 0;
  }

  FundItem resetArchive(int id) {
    database.execute('BEGIN IMMEDIATE');
    try {
      final item = find(id);
      if (item == null) throw const ApiError(404, 'Fundstück nicht gefunden.');
      if (!item.isAssigned) {
        throw const ApiError(
          409,
          'Nur archivierte Fundstücke können zurückgesetzt werden.',
        );
      }
      // Messages are removed by the claims foreign-key cascade.
      database.execute('DELETE FROM claims WHERE item_id = ?', [id]);
      database.execute('UPDATE items SET returned_at = NULL WHERE id = ?', [
        id,
      ]);
      final reset = find(id)!;
      database.execute('COMMIT');
      return reset;
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  FundItem add({
    required String title,
    required String description,
    required String location,
    required DateTime foundOn,
    required ItemCategory category,
    Uint8List? photo,
    int? createdBy,
  }) {
    database.execute(
      'INSERT INTO items (title, description, location, found_on, category, photo, created_by) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        title,
        description,
        location,
        dateOnly(foundOn),
        category.name,
        photo,
        createdBy,
      ],
    );
    return find(database.lastInsertRowId)!;
  }

  FundItem update(
    int id, {
    required String title,
    required String description,
    required String location,
    required DateTime foundOn,
    required ItemCategory category,
    Uint8List? photo,
  }) {
    database.execute(
      'UPDATE items SET title = ?, description = ?, location = ?, found_on = ?, category = ?, photo = COALESCE(?, photo) WHERE id = ?',
      [
        title,
        description,
        location,
        dateOnly(foundOn),
        category.name,
        photo,
        id,
      ],
    );
    return find(id)!;
  }

  FundItem markReturned(int id, DateTime now) {
    final item = find(id);
    if (item == null) throw const ApiError(404, 'Fundstück nicht gefunden.');
    if (!item.isAssigned || item.returnedAt != null) {
      throw const ApiError(
        409,
        'Nur zugeordnete, noch nicht zurückgegebene Fundstücke können bestätigt werden.',
      );
    }
    database.execute('UPDATE items SET returned_at = ? WHERE id = ?', [
      now.toUtc().toIso8601String(),
      id,
    ]);
    return find(id)!;
  }

  FundItem _fromRow(Row row) => FundItem(
    id: row['id'] as int,
    title: row['title'] as String,
    description: row['description'] as String,
    location: row['location'] as String,
    foundOn: DateTime.parse(row['found_on'] as String),
    category: ItemCategory.values.byName(row['category'] as String),
    hasPhoto: row['has_photo'] == 1,
    createdBy: row['created_by'] as int?,
    creatorName: row['creator_name'] as String?,
    ownerName: row['owner_name'] as String?,
    isAssigned: row['is_assigned'] == 1,
    returnedAt: row['returned_at'] == null
        ? null
        : DateTime.parse(row['returned_at'] as String),
  );

  void close() => database.close();
}
