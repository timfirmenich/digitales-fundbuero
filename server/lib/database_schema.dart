import 'package:sqlite3/sqlite3.dart';

/// Öffnet die Datenbank und bringt sie auf den aktuellen Stand.
///
/// Das Schema umfasst alle fünf Tabellen. Es gehört bewusst keinem einzelnen
/// Store: [ItemStore], [AccountStore], [ClaimStore] und [MessageStore]
/// arbeiten auf derselben Verbindung und teilen sich Fremdschlüssel und
/// Indizes. Migrationen sind additiv – bestehende Einträge und ihre IDs
/// bleiben erhalten.
Database openFundbueroDatabase(String path) {
  final database = sqlite3.open(path);
  database.execute('PRAGMA foreign_keys = ON');
  database.execute('PRAGMA busy_timeout = 5000');
  database.execute('''
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      username TEXT NOT NULL UNIQUE COLLATE NOCASE,
      display_name TEXT NOT NULL,
      password_hash TEXT NOT NULL,
      role TEXT NOT NULL CHECK(role IN ('admin', 'member')),
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1))
    )
  ''');
  database.execute('''
    CREATE TABLE IF NOT EXISTS sessions (
      token_hash TEXT PRIMARY KEY,
      user_id INTEGER NOT NULL REFERENCES users(id),
      expires_at INTEGER NOT NULL
    )
  ''');
  database.execute(
    'CREATE INDEX IF NOT EXISTS sessions_user ON sessions(user_id)',
  );
  database.execute('''
    CREATE TABLE IF NOT EXISTS items (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      title TEXT NOT NULL,
      description TEXT NOT NULL,
      location TEXT NOT NULL,
      found_on TEXT NOT NULL,
      category TEXT NOT NULL
    )
  ''');
  // Additive migration: existing entries and their IDs remain unchanged.
  final columns = database
      .select('PRAGMA table_info(items)')
      .map((row) => row['name'] as String)
      .toSet();
  if (!columns.contains('photo')) {
    database.execute('ALTER TABLE items ADD COLUMN photo BLOB');
  }
  if (!columns.contains('created_by')) {
    database.execute(
      'ALTER TABLE items ADD COLUMN created_by INTEGER REFERENCES users(id)',
    );
  }
  if (!columns.contains('returned_at')) {
    database.execute('ALTER TABLE items ADD COLUMN returned_at TEXT');
  }
  database.execute('''
    CREATE TABLE IF NOT EXISTS claims (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE CASCADE,
      claimant_id INTEGER NOT NULL REFERENCES users(id),
      message TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending', 'accepted', 'rejected')),
      created_at TEXT NOT NULL,
      reply TEXT,
      reviewed_at TEXT,
      reviewed_by INTEGER REFERENCES users(id),
      UNIQUE(item_id, claimant_id)
    )
  ''');
  database.execute(
    "CREATE UNIQUE INDEX IF NOT EXISTS claims_one_accepted ON claims(item_id) WHERE status = 'accepted'",
  );
  database.execute(
    'CREATE INDEX IF NOT EXISTS claims_claimant ON claims(claimant_id)',
  );
  database.execute('''
    CREATE TABLE IF NOT EXISTS chat_messages (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      claim_id INTEGER NOT NULL REFERENCES claims(id) ON DELETE CASCADE,
      sender_id INTEGER NOT NULL REFERENCES users(id),
      text TEXT NOT NULL CHECK(length(trim(text)) BETWEEN 1 AND 2000),
      created_at TEXT NOT NULL
    )
  ''');
  database.execute(
    'CREATE INDEX IF NOT EXISTS chat_messages_claim ON chat_messages(claim_id, id)',
  );
  return database;
}
