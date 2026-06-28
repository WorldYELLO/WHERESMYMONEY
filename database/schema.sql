PRAGMA foreign_keys = ON;

CREATE TABLE tasks (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  start_date TEXT NOT NULL,
  end_date TEXT NOT NULL,
  note TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  CHECK (start_date <= end_date)
);

CREATE TABLE import_files (
  id TEXT PRIMARY KEY,
  task_id TEXT NOT NULL,
  source TEXT NOT NULL,
  file_name TEXT NOT NULL,
  file_path TEXT,
  file_size_bytes INTEGER,
  file_hash TEXT,
  mime_type TEXT,
  parser_name TEXT,
  status TEXT NOT NULL DEFAULT 'pending',
  total_rows INTEGER NOT NULL DEFAULT 0,
  parsed_rows INTEGER NOT NULL DEFAULT 0,
  failed_rows INTEGER NOT NULL DEFAULT 0,
  error_message TEXT,
  parsed_at TEXT,
  confirmed_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE RESTRICT,
  CHECK (source IN ('wechat', 'alipay', 'bank', 'manual', 'other')),
  CHECK (status IN ('pending', 'parsing', 'parsed', 'failed', 'partial_success', 'confirmed')),
  CHECK (total_rows >= 0),
  CHECK (parsed_rows >= 0),
  CHECK (failed_rows >= 0)
);

CREATE TABLE categories (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL,
  name TEXT NOT NULL,
  icon TEXT,
  color_hex TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_system INTEGER NOT NULL DEFAULT 1,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  CHECK (is_system IN (0, 1)),
  CHECK (is_active IN (0, 1))
);

CREATE TABLE transactions (
  id TEXT PRIMARY KEY,
  task_id TEXT NOT NULL,
  import_file_id TEXT,
  category_id TEXT NOT NULL DEFAULT 'cat_other',
  source TEXT NOT NULL,
  payment_channel TEXT NOT NULL DEFAULT 'other',
  direction TEXT NOT NULL,
  amount_cent INTEGER NOT NULL,
  currency TEXT NOT NULL DEFAULT 'CNY',
  transaction_time TEXT NOT NULL,
  merchant TEXT,
  platform TEXT DEFAULT 'other',
  description TEXT,
  raw_description TEXT,
  external_transaction_id TEXT,
  transaction_fingerprint TEXT,
  category_source TEXT NOT NULL DEFAULT 'auto',
  category_rule TEXT,
  is_duplicate_suspected INTEGER NOT NULL DEFAULT 0,
  raw_data_json TEXT,
  note TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE RESTRICT,
  FOREIGN KEY (import_file_id) REFERENCES import_files(id) ON DELETE RESTRICT,
  FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT,
  CHECK (source IN ('wechat', 'alipay', 'bank', 'manual', 'other')),
  CHECK (payment_channel IN ('wechat', 'alipay', 'bank_card', 'cash', 'other')),
  CHECK (direction IN ('expense', 'income', 'transfer')),
  CHECK (amount_cent >= 0),
  CHECK (category_source IN ('auto', 'manual', 'imported', 'unknown')),
  CHECK (is_duplicate_suspected IN (0, 1)),
  CHECK (source = 'manual' OR import_file_id IS NOT NULL)
);

CREATE TABLE duplicate_groups (
  id TEXT PRIMARY KEY,
  task_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open',
  reason TEXT,
  match_rule TEXT,
  confidence REAL NOT NULL DEFAULT 0,
  amount_cent INTEGER,
  representative_transaction_time TEXT,
  resolved_action TEXT NOT NULL DEFAULT 'none',
  resolved_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  FOREIGN KEY (task_id) REFERENCES tasks(id) ON DELETE RESTRICT,
  CHECK (status IN ('open', 'resolved', 'ignored')),
  CHECK (confidence >= 0 AND confidence <= 1),
  CHECK (amount_cent IS NULL OR amount_cent >= 0),
  CHECK (resolved_action IN ('none', 'keep_all', 'delete_selected', 'cancel_mark'))
);

CREATE TABLE duplicate_group_items (
  id TEXT PRIMARY KEY,
  duplicate_group_id TEXT NOT NULL,
  transaction_id TEXT NOT NULL,
  match_role TEXT NOT NULL DEFAULT 'candidate',
  similarity_score REAL NOT NULL DEFAULT 0,
  match_details_json TEXT,
  user_decision TEXT NOT NULL DEFAULT 'pending',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  FOREIGN KEY (duplicate_group_id) REFERENCES duplicate_groups(id) ON DELETE CASCADE,
  FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE CASCADE,
  CHECK (match_role IN ('primary', 'candidate')),
  CHECK (similarity_score >= 0 AND similarity_score <= 1),
  CHECK (user_decision IN ('pending', 'keep', 'delete', 'not_duplicate'))
);

CREATE TABLE app_settings (
  id TEXT PRIMARY KEY,
  key TEXT NOT NULL,
  value TEXT,
  value_type TEXT NOT NULL DEFAULT 'string',
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  deleted_at TEXT,
  CHECK (value_type IN ('string', 'int', 'bool', 'json'))
);

CREATE INDEX idx_tasks_deleted_at
ON tasks(deleted_at);

CREATE INDEX idx_import_files_task_status
ON import_files(task_id, status, deleted_at);

CREATE INDEX idx_import_files_task_source
ON import_files(task_id, source, deleted_at);

CREATE UNIQUE INDEX idx_import_files_task_source_hash_active
ON import_files(task_id, source, file_hash)
WHERE deleted_at IS NULL AND file_hash IS NOT NULL;

CREATE UNIQUE INDEX idx_categories_code_active
ON categories(code)
WHERE deleted_at IS NULL;

CREATE INDEX idx_transactions_task_time
ON transactions(task_id, transaction_time DESC, deleted_at);

CREATE INDEX idx_transactions_task_direction_time
ON transactions(task_id, direction, transaction_time DESC, deleted_at);

CREATE INDEX idx_transactions_task_category
ON transactions(task_id, category_id, deleted_at);

CREATE INDEX idx_transactions_task_source
ON transactions(task_id, source, deleted_at);

CREATE INDEX idx_transactions_task_payment_channel
ON transactions(task_id, payment_channel, deleted_at);

CREATE INDEX idx_transactions_task_platform
ON transactions(task_id, platform, deleted_at);

CREATE INDEX idx_transactions_import_file
ON transactions(import_file_id, deleted_at);

CREATE INDEX idx_transactions_duplicate_detection
ON transactions(task_id, amount_cent, direction, transaction_time, deleted_at);

CREATE UNIQUE INDEX idx_transactions_import_fingerprint_active
ON transactions(import_file_id, transaction_fingerprint)
WHERE deleted_at IS NULL
  AND import_file_id IS NOT NULL
  AND transaction_fingerprint IS NOT NULL;

CREATE INDEX idx_duplicate_groups_task_status
ON duplicate_groups(task_id, status, deleted_at);

CREATE INDEX idx_duplicate_group_items_group
ON duplicate_group_items(duplicate_group_id, deleted_at);

CREATE INDEX idx_duplicate_group_items_transaction
ON duplicate_group_items(transaction_id, deleted_at);

CREATE UNIQUE INDEX idx_duplicate_group_items_active_pair
ON duplicate_group_items(duplicate_group_id, transaction_id)
WHERE deleted_at IS NULL;

CREATE UNIQUE INDEX idx_app_settings_key_active
ON app_settings(key)
WHERE deleted_at IS NULL;

INSERT OR IGNORE INTO categories (
  id, code, name, icon, color_hex, sort_order, is_system, is_active, created_at, updated_at
) VALUES
('cat_food', 'food', '餐饮', 'restaurant', '#4CAF50', 10, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_transport', 'transport', '交通', 'directions_car', '#2196F3', 20, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_shopping', 'shopping', '购物', 'shopping_bag', '#9C27B0', 30, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_learning', 'learning', '学习', 'school', '#3F51B5', 40, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_entertainment', 'entertainment', '娱乐', 'movie', '#FF9800', 50, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_medical', 'medical', '医疗', 'local_hospital', '#E91E63', 60, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_housing', 'housing', '住房', 'home', '#795548', 70, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_transfer', 'transfer', '转账', 'swap_horiz', '#607D8B', 80, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('cat_other', 'other', '其他', 'more_horiz', '#9E9E9E', 90, 1, 1, '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z');

INSERT OR IGNORE INTO app_settings (
  id, key, value, value_type, created_at, updated_at
) VALUES
('setting_large_expense_threshold_cent', 'large_expense_threshold_cent', '100000', 'int', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('setting_default_currency', 'default_currency', 'CNY', 'string', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z');
