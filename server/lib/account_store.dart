import 'package:fundbuero_shared/user_account.dart';
import 'package:sqlite3/sqlite3.dart';
import 'api_error.dart';

class AccountStore {
  AccountStore(this.database);
  final Database database;

  bool get needsSetup =>
      database.select('SELECT id FROM users LIMIT 1').isEmpty;

  UserAccount? find(int id) {
    final rows = database.select('SELECT * FROM users WHERE id = ?', [id]);
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  ({UserAccount user, String passwordHash})? credentials(String username) {
    final rows = database.select('SELECT * FROM users WHERE username = ?', [
      username,
    ]);
    if (rows.isEmpty) return null;
    return (
      user: _fromRow(rows.first),
      passwordHash: rows.first['password_hash'] as String,
    );
  }

  List<UserAccount> list() => database
      .select('SELECT * FROM users ORDER BY display_name, id')
      .map(_fromRow)
      .toList();

  UserAccount create({
    required String username,
    required String displayName,
    required String passwordHash,
    required UserRole role,
    bool firstAdmin = false,
  }) {
    database.execute('BEGIN IMMEDIATE');
    try {
      if (firstAdmin && !needsSetup) {
        throw const ApiError(
          409,
          'Das Admin-Konto wurde bereits eingerichtet. Bitte anmelden.',
        );
      }
      if (credentials(username) != null) {
        throw const ApiError(409, 'Dieser Benutzername ist bereits vergeben.');
      }
      database.execute(
        'INSERT INTO users (username, display_name, password_hash, role) VALUES (?, ?, ?, ?)',
        [username, displayName, passwordHash, role.name],
      );
      final user = find(database.lastInsertRowId)!;
      database.execute('COMMIT');
      return user;
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  UserAccount update({
    required int actorId,
    required int id,
    String? displayName,
    UserRole? role,
    bool? isActive,
    String? passwordHash,
  }) {
    database.execute('BEGIN IMMEDIATE');
    try {
      final actor = find(actorId);
      if (actor == null || !actor.isActive || !actor.isAdmin) {
        throw const ApiError(
          403,
          'Für diese Aktion sind Admin-Rechte erforderlich.',
        );
      }
      final current = find(id);
      if (current == null) throw const ApiError(404, 'Konto nicht gefunden.');
      if (actorId == id &&
          (role == UserRole.member ||
              isActive == false ||
              passwordHash != null)) {
        throw const ApiError(
          409,
          'Das eigene Admin-Konto kann hier nicht gesperrt oder herabgestuft werden. '
          'Das eigene Passwort änderst du unter Mein Konto.',
        );
      }
      final newRole = role ?? current.role;
      final active = isActive ?? current.isActive;
      database.execute(
        'UPDATE users SET display_name = ?, role = ?, is_active = ? WHERE id = ?',
        [displayName ?? current.displayName, newRole.name, active ? 1 : 0, id],
      );
      if (passwordHash != null) {
        database.execute('UPDATE users SET password_hash = ? WHERE id = ?', [
          passwordHash,
          id,
        ]);
      }
      final admins =
          database
                  .select(
                    "SELECT count(*) AS total FROM users WHERE role = 'admin' AND is_active = 1",
                  )
                  .first['total']
              as int;
      if (admins == 0) {
        throw const ApiError(
          409,
          'Mindestens ein aktives Admin-Konto muss bestehen bleiben.',
        );
      }
      if (passwordHash != null || !active || newRole != current.role) {
        database.execute('DELETE FROM sessions WHERE user_id = ?', [id]);
      }
      final result = find(id)!;
      database.execute('COMMIT');
      return result;
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  void changePassword(int id, String previousHash, String newHash) {
    database.execute('BEGIN IMMEDIATE');
    try {
      final rows = database.select(
        'SELECT password_hash, is_active FROM users WHERE id = ?',
        [id],
      );
      if (rows.isEmpty ||
          rows.first['is_active'] != 1 ||
          rows.first['password_hash'] != previousHash) {
        throw const ApiError(
          409,
          'Das Konto wurde zwischenzeitlich geändert. Bitte erneut anmelden.',
        );
      }
      database.execute('UPDATE users SET password_hash = ? WHERE id = ?', [
        newHash,
        id,
      ]);
      database.execute('DELETE FROM sessions WHERE user_id = ?', [id]);
      database.execute('COMMIT');
    } catch (_) {
      database.execute('ROLLBACK');
      rethrow;
    }
  }

  void saveSession(
    String tokenHash,
    int userId,
    DateTime expiresAt,
    DateTime now,
  ) {
    database.execute('DELETE FROM sessions WHERE expires_at <= ?', [
      now.millisecondsSinceEpoch,
    ]);
    database.execute(
      'INSERT INTO sessions (token_hash, user_id, expires_at) VALUES (?, ?, ?)',
      [tokenHash, userId, expiresAt.millisecondsSinceEpoch],
    );
  }

  UserAccount? sessionUser(String tokenHash, DateTime now) {
    final rows = database.select(
      '''
      SELECT u.* FROM users u JOIN sessions s ON s.user_id = u.id
      WHERE s.token_hash = ? AND s.expires_at > ? AND u.is_active = 1
    ''',
      [tokenHash, now.millisecondsSinceEpoch],
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  void deleteSession(String tokenHash) => database.execute(
    'DELETE FROM sessions WHERE token_hash = ?',
    [tokenHash],
  );

  UserAccount _fromRow(Row row) => UserAccount(
    id: row['id'] as int,
    username: row['username'] as String,
    displayName: row['display_name'] as String,
    role: UserRole.values.byName(row['role'] as String),
    isActive: row['is_active'] == 1,
  );
}
