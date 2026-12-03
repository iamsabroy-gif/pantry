// Local tables and triggers for family sharing (see family_sharing.md).
//
// Every insert, update and delete on the shared tables is recorded in
// sync_outbox by SQLite triggers, so no repository method has to remember to
// do it. The triggers only fire while this phone is in a family
// (sync_state.enabled) and not while it is applying changes from the server
// (sync_state.applying), so remote changes are never sent back out.
//
// These tables are plain SQL (not drift tables): only lib/sync touches them.

/// Tables whose rows are shared within a family. App settings stay per phone.
const syncedTables = [
  'orders',
  'products',
  'stock_batches',
  'consumption_events',
];

const _nowMs = "CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)";
const _active =
    'WHEN (SELECT enabled = 1 AND applying = 0 FROM sync_state WHERE id = 1)';
const _device = '(SELECT device_id FROM sync_state WHERE id = 1)';

List<String> syncSchemaStatements() => [
  '''
  CREATE TABLE IF NOT EXISTS sync_state (
    id INTEGER PRIMARY KEY CHECK (id = 1),
    enabled INTEGER NOT NULL DEFAULT 0,
    applying INTEGER NOT NULL DEFAULT 0,
    device_id TEXT NOT NULL,
    family_id TEXT,
    family_json TEXT,
    cursor INTEGER NOT NULL DEFAULT 0,
    last_sync_ms INTEGER
  )''',
  // 24 hex characters: this phone's id for the server.
  '''
  INSERT OR IGNORE INTO sync_state (id, device_id)
  VALUES (1, lower(hex(randomblob(12))))''',
  // One row per local change, until the server has it.
  '''
  CREATE TABLE IF NOT EXISTS sync_outbox (
    seq INTEGER PRIMARY KEY AUTOINCREMENT,
    tbl TEXT NOT NULL,
    row_id TEXT NOT NULL,
    op TEXT NOT NULL,
    prev_remaining REAL,
    ms INTEGER NOT NULL
  )''',
  // When each row last changed, and on which phone: the newer edit wins.
  '''
  CREATE TABLE IF NOT EXISTS sync_rows (
    tbl TEXT NOT NULL,
    row_id TEXT NOT NULL,
    ms INTEGER NOT NULL,
    device TEXT NOT NULL,
    deleted INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (tbl, row_id)
  )''',
  // Rows merged into another (to_id) or dropped as duplicates (to_id NULL).
  '''
  CREATE TABLE IF NOT EXISTS sync_aliases (
    tbl TEXT NOT NULL,
    from_id TEXT NOT NULL,
    to_id TEXT,
    PRIMARY KEY (tbl, from_id)
  )''',
  for (final t in syncedTables) ..._triggers(t),
];

List<String> _triggers(String t) {
  final prev = t == 'stock_batches' ? 'OLD.remaining' : 'NULL';
  String body(String op, String row, String prevExpr, int deleted) =>
      '''
    INSERT INTO sync_outbox (tbl, row_id, op, prev_remaining, ms)
    VALUES ('$t', $row, '$op', $prevExpr, $_nowMs);
    INSERT OR REPLACE INTO sync_rows (tbl, row_id, ms, device, deleted)
    VALUES ('$t', $row, $_nowMs, $_device, $deleted);''';
  return [
    '''
    CREATE TRIGGER IF NOT EXISTS sync_${t}_ins AFTER INSERT ON $t $_active
    BEGIN ${body('i', 'NEW.id', 'NULL', 0)} END''',
    '''
    CREATE TRIGGER IF NOT EXISTS sync_${t}_upd AFTER UPDATE ON $t $_active
    BEGIN ${body('u', 'NEW.id', prev, 0)} END''',
    '''
    CREATE TRIGGER IF NOT EXISTS sync_${t}_del AFTER DELETE ON $t $_active
    BEGIN ${body('d', 'OLD.id', 'NULL', 1)} END''',
  ];
}
