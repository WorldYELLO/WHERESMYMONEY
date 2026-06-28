# WHERE’S MY MONEY SQLite 数据库设计

## 1. 数据库设计总览

WHERE’S MY MONEY 的 MVP 第一版采用 SQLite 作为本地数据库。数据库设计以“统计任务”为核心，围绕任务管理导入文件、交易记录、交易分类和疑似重复交易。

核心原则：

- 使用本地 SQLite，默认不上传云端。
- 所有表都包含 `id`、`created_at`、`updated_at`、`deleted_at`。
- `id` 使用应用层生成的 UUID 字符串，便于未来导出、恢复、同步或跨设备合并。
- 所有金额使用整数分存储，例如 12.34 元存为 `1234`，避免浮点误差。
- 时间字段使用 UTC ISO 8601 字符串，例如 `2026-06-27T10:30:00Z`。
- 所有业务查询默认排除 `deleted_at IS NOT NULL` 的软删除数据。
- 疑似重复交易只做标记和分组，不自动删除。
- 用户手动修改分类后，交易记录需要保留分类来源。

### 1.1 时间字段选择

时间字段采用 `TEXT` 类型保存 UTC ISO 8601 字符串。

选择理由：

- 方便 Flutter/Dart 使用 `DateTime.parse()` 和 `toIso8601String()` 处理。
- UTC 时间可以避免跨时区统计和导入时的歧义。
- ISO 8601 字符串在统一格式下可以按字典序排序，适合 SQLite 范围查询。
- 数据导出为 CSV 时更易读，适合作品集和调试。

约定：

- `created_at`、`updated_at`、`deleted_at` 使用完整 UTC 时间。
- `transaction_time` 使用完整 UTC 时间。
- `start_date`、`end_date` 使用日期字符串 `YYYY-MM-DD`，表示用户选择的本地统计日期范围。

---

## 2. ER 关系说明

### 2.1 关系概览

- 一个 `Task` 可以关联多个 `ImportFile`。
- 一个 `Task` 可以关联多条 `Transaction`。
- 一个 `ImportFile` 可以解析出多条 `Transaction`。
- 手动录入的 `Transaction` 可以没有 `import_file_id`。
- 一个 `Category` 可以关联多条 `Transaction`。
- 一个 `Task` 可以关联多个 `DuplicateGroup`。
- 一个 `DuplicateGroup` 通过 `DuplicateGroupItem` 关联多条疑似重复的 `Transaction`。
- `AppSetting` 独立存储应用级配置。

### 2.2 Mermaid ER 图

```mermaid
erDiagram
  tasks ||--o{ import_files : has
  tasks ||--o{ transactions : owns
  tasks ||--o{ duplicate_groups : has
  import_files ||--o{ transactions : parses
  categories ||--o{ transactions : classifies
  duplicate_groups ||--o{ duplicate_group_items : contains
  transactions ||--o{ duplicate_group_items : appears_in

  tasks {
    TEXT id PK
    TEXT name
    TEXT start_date
    TEXT end_date
  }

  import_files {
    TEXT id PK
    TEXT task_id FK
    TEXT source
    TEXT status
  }

  transactions {
    TEXT id PK
    TEXT task_id FK
    TEXT import_file_id FK
    TEXT category_id FK
    INTEGER amount_cent
    TEXT direction
  }

  categories {
    TEXT id PK
    TEXT code
    TEXT name
  }

  duplicate_groups {
    TEXT id PK
    TEXT task_id FK
    TEXT status
  }

  duplicate_group_items {
    TEXT id PK
    TEXT duplicate_group_id FK
    TEXT transaction_id FK
  }
```

---

## 3. 表字段设计

### 3.1 `tasks` 统计任务表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成 UUID | 任务 ID |
| name | TEXT | 是 | 无 | 任务名称，例如“2026 年 6 月消费复盘” |
| start_date | TEXT | 是 | 无 | 统计开始日期，格式 `YYYY-MM-DD` |
| end_date | TEXT | 是 | 无 | 统计结束日期，格式 `YYYY-MM-DD` |
| note | TEXT | 否 | NULL | 任务备注 |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

### 3.2 `import_files` 导入文件表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成 UUID | 导入文件 ID |
| task_id | TEXT | 是 | 无 | 所属统计任务 |
| source | TEXT | 是 | 无 | 来源：`wechat`、`alipay`、`bank`、`manual`、`other` |
| file_name | TEXT | 是 | 无 | 原始文件名 |
| file_path | TEXT | 否 | NULL | App 本地可访问的文件路径或缓存路径 |
| file_size_bytes | INTEGER | 否 | NULL | 文件大小 |
| file_hash | TEXT | 否 | NULL | 文件哈希，用于识别重复导入 |
| mime_type | TEXT | 否 | NULL | 文件 MIME 类型 |
| parser_name | TEXT | 否 | NULL | 使用的解析器名称 |
| status | TEXT | 是 | `pending` | 解析状态 |
| total_rows | INTEGER | 是 | 0 | 文件总行数或识别到的原始记录数 |
| parsed_rows | INTEGER | 是 | 0 | 解析成功行数 |
| failed_rows | INTEGER | 是 | 0 | 解析失败行数 |
| error_message | TEXT | 否 | NULL | 解析失败原因或摘要 |
| parsed_at | TEXT | 否 | NULL | 解析完成时间 |
| confirmed_at | TEXT | 否 | NULL | 用户确认导入结果时间 |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

### 3.3 `categories` 分类表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成固定 ID 或 UUID | 分类 ID |
| code | TEXT | 是 | 无 | 分类编码，例如 `food` |
| name | TEXT | 是 | 无 | 分类名称，例如“餐饮” |
| icon | TEXT | 否 | NULL | 图标名称，供 UI 使用 |
| color_hex | TEXT | 否 | NULL | 分类颜色，格式如 `#4CAF50` |
| sort_order | INTEGER | 是 | 0 | 展示排序 |
| is_system | INTEGER | 是 | 1 | 是否系统内置分类，0/1 |
| is_active | INTEGER | 是 | 1 | 是否启用，0/1 |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

### 3.4 `transactions` 交易记录表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成 UUID | 交易 ID |
| task_id | TEXT | 是 | 无 | 所属统计任务 |
| import_file_id | TEXT | 否 | NULL | 所属导入文件；手动录入可为空 |
| category_id | TEXT | 是 | `cat_other` | 当前交易分类 |
| source | TEXT | 是 | 无 | 数据来源：`wechat`、`alipay`、`bank`、`manual`、`other` |
| payment_channel | TEXT | 是 | `other` | 支付渠道：`wechat`、`alipay`、`bank_card`、`cash`、`other` |
| direction | TEXT | 是 | 无 | 方向：`expense`、`income`、`transfer` |
| amount_cent | INTEGER | 是 | 无 | 金额，单位为分，始终为非负整数 |
| currency | TEXT | 是 | `CNY` | 币种 |
| transaction_time | TEXT | 是 | 无 | 交易发生时间，UTC ISO 8601 |
| merchant | TEXT | 否 | NULL | 商户、交易对方或收款方 |
| platform | TEXT | 否 | `other` | 消费平台，例如 `taobao`、`jd`、`meituan`、`offline`、`other` |
| description | TEXT | 否 | NULL | 标准化备注 |
| raw_description | TEXT | 否 | NULL | 原始账单备注 |
| external_transaction_id | TEXT | 否 | NULL | 第三方账单中的交易号或流水号 |
| transaction_fingerprint | TEXT | 否 | NULL | 交易指纹，用于幂等导入和重复识别 |
| category_source | TEXT | 是 | `auto` | 分类来源：`auto`、`manual`、`imported`、`unknown` |
| category_rule | TEXT | 否 | NULL | 命中的自动分类规则 |
| is_duplicate_suspected | INTEGER | 是 | 0 | 是否疑似重复，0/1 |
| raw_data_json | TEXT | 否 | NULL | 原始行数据 JSON，便于排查解析问题 |
| note | TEXT | 否 | NULL | 用户备注 |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

### 3.5 `duplicate_groups` 疑似重复交易组表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成 UUID | 疑似重复组 ID |
| task_id | TEXT | 是 | 无 | 所属统计任务 |
| status | TEXT | 是 | `open` | 状态：`open`、`resolved`、`ignored` |
| reason | TEXT | 否 | NULL | 标记为疑似重复的原因摘要 |
| match_rule | TEXT | 否 | NULL | 使用的检测规则名称 |
| confidence | REAL | 是 | 0 | 相似度置信度，0 到 1 |
| amount_cent | INTEGER | 否 | NULL | 该组交易的参考金额 |
| representative_transaction_time | TEXT | 否 | NULL | 代表交易时间 |
| resolved_action | TEXT | 是 | `none` | 处理动作：`none`、`keep_all`、`delete_selected`、`cancel_mark` |
| resolved_at | TEXT | 否 | NULL | 用户处理时间 |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

### 3.6 `duplicate_group_items` 疑似重复交易组明细表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成 UUID | 明细 ID |
| duplicate_group_id | TEXT | 是 | 无 | 所属疑似重复组 |
| transaction_id | TEXT | 是 | 无 | 关联交易 |
| match_role | TEXT | 是 | `candidate` | 角色：`primary`、`candidate` |
| similarity_score | REAL | 是 | 0 | 当前交易与组内参考交易的相似度 |
| match_details_json | TEXT | 否 | NULL | 命中规则详情 JSON |
| user_decision | TEXT | 是 | `pending` | 用户决定：`pending`、`keep`、`delete`、`not_duplicate` |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

### 3.7 `app_settings` 应用设置表

| 字段名 | 类型 | 必填 | 默认值 | 说明 |
| --- | --- | --- | --- | --- |
| id | TEXT | 是 | 应用生成 UUID | 设置 ID |
| key | TEXT | 是 | 无 | 设置键，例如 `large_expense_threshold_cent` |
| value | TEXT | 否 | NULL | 设置值，统一用文本保存 |
| value_type | TEXT | 是 | `string` | 值类型：`string`、`int`、`bool`、`json` |
| created_at | TEXT | 是 | 应用写入当前 UTC 时间 | 创建时间 |
| updated_at | TEXT | 是 | 应用写入当前 UTC 时间 | 更新时间 |
| deleted_at | TEXT | 否 | NULL | 软删除时间 |

---

## 4. SQLite CREATE TABLE 语句

> 建议 App 启动数据库连接后执行 `PRAGMA foreign_keys = ON;`。

```sql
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
```

---

## 5. 必要索引设计

```sql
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
```

---

## 6. 默认分类初始化数据

默认分类建议使用固定 ID，便于交易表默认引用 `cat_other`。

```sql
INSERT INTO categories (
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
```

可选应用设置初始化：

```sql
INSERT INTO app_settings (
  id, key, value, value_type, created_at, updated_at
) VALUES
('setting_large_expense_threshold_cent', 'large_expense_threshold_cent', '100000', 'int', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z'),
('setting_default_currency', 'default_currency', 'CNY', 'string', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z');
```

---

## 7. 状态枚举设计

### 7.1 ImportFileStatus

| 值 | 说明 |
| --- | --- |
| pending | 已加入队列，尚未解析 |
| parsing | 正在解析 |
| parsed | 解析成功 |
| failed | 解析失败，没有可用交易 |
| partial_success | 部分成功，部分行失败 |
| confirmed | 用户已确认导入结果 |

### 7.2 TransactionDirection

| 值 | 说明 |
| --- | --- |
| expense | 支出 |
| income | 收入 |
| transfer | 转账，不默认计入总支出或总收入 |

### 7.3 TransactionSource

| 值 | 说明 |
| --- | --- |
| wechat | 微信支付账单 |
| alipay | 支付宝账单 |
| bank | 银行卡或通用银行流水 |
| manual | 用户手动录入 |
| other | 其他来源 |

### 7.4 PaymentChannel

| 值 | 说明 |
| --- | --- |
| wechat | 微信支付 |
| alipay | 支付宝 |
| bank_card | 银行卡 |
| cash | 现金 |
| other | 其他支付渠道 |

### 7.5 CategorySource

| 值 | 说明 |
| --- | --- |
| auto | App 根据关键词自动分类 |
| manual | 用户手动修改分类 |
| imported | 来源账单自带分类 |
| unknown | 未知来源 |

### 7.6 DuplicateGroupStatus

| 值 | 说明 |
| --- | --- |
| open | 待用户处理 |
| resolved | 已处理 |
| ignored | 用户选择忽略该组提示 |

### 7.7 DuplicateResolvedAction

| 值 | 说明 |
| --- | --- |
| none | 尚未处理 |
| keep_all | 保留全部交易 |
| delete_selected | 删除用户选择的交易 |
| cancel_mark | 取消重复标记 |

---

## 8. 关键业务规则说明

### 8.1 任务与时间范围

- 每条交易必须属于一个 `task_id`。
- 导入交易时，应按任务的 `start_date` 和 `end_date` 过滤。
- 交易时间使用 `transaction_time`，统计页面默认只统计当前任务下未删除交易。

### 8.2 金额规则

- `amount_cent` 始终为非负整数。
- 支出、收入、转账由 `direction` 表示，不用负数金额表示支出。
- 净流出计算方式为：`总支出 - 总收入`。
- `transfer` 默认不计入总支出和总收入，除非后续产品定义转账统计口径。

### 8.3 导入文件与交易关联

- 来源不是 `manual` 的交易必须有 `import_file_id`。
- 来源是 `manual` 的交易允许没有 `import_file_id`。
- 删除导入文件时，建议软删除该文件及其解析出的交易。
- 重新解析同一个文件时，应使用 `file_hash` 和 `transaction_fingerprint` 避免重复导入。

### 8.4 分类规则

- 自动分类写入 `category_source = 'auto'`。
- 用户修改分类后，必须写入 `category_source = 'manual'`。
- 用户手动分类优先于自动分类，后续重新分类不应覆盖手动分类。
- 无法识别的交易归类为 `cat_other`。

### 8.5 疑似重复交易规则

- 疑似重复检测只创建 `duplicate_groups` 和 `duplicate_group_items`，并将相关交易的 `is_duplicate_suspected` 置为 1。
- App 不自动删除疑似重复交易。
- 用户选择删除某条交易时，只设置该交易 `deleted_at`，不做物理删除。
- 如果用户取消重复标记，需要将对应组状态更新为 `resolved` 或 `ignored`，并重新计算相关交易的 `is_duplicate_suspected`。

### 8.6 软删除规则

- 所有业务查询默认增加 `deleted_at IS NULL`。
- 软删除任务时，建议在一个事务中软删除任务、导入文件、交易、重复组和重复组明细。
- 统计分析、导出 CSV、重复检测都不应包含软删除交易。

### 8.7 导入状态流转

建议流转：

```text
pending -> parsing -> parsed -> confirmed
pending -> parsing -> partial_success -> confirmed
pending -> parsing -> failed
failed -> parsing -> parsed
failed -> parsing -> partial_success
```

---

## 9. 示例查询 SQL

### 9.1 查询某个任务的总支出、总收入、净流出

```sql
WITH summary AS (
  SELECT
    COALESCE(SUM(CASE WHEN direction = 'expense' THEN amount_cent ELSE 0 END), 0) AS total_expense_cent,
    COALESCE(SUM(CASE WHEN direction = 'income' THEN amount_cent ELSE 0 END), 0) AS total_income_cent
  FROM transactions
  WHERE task_id = :task_id
    AND deleted_at IS NULL
)
SELECT
  total_expense_cent,
  total_income_cent,
  total_expense_cent - total_income_cent AS net_outflow_cent
FROM summary;
```

### 9.2 按分类统计支出

```sql
SELECT
  c.id AS category_id,
  c.name AS category_name,
  c.code AS category_code,
  COALESCE(SUM(t.amount_cent), 0) AS total_expense_cent,
  COUNT(*) AS transaction_count
FROM transactions t
JOIN categories c ON c.id = t.category_id
WHERE t.task_id = :task_id
  AND t.direction = 'expense'
  AND t.deleted_at IS NULL
  AND c.deleted_at IS NULL
GROUP BY c.id, c.name, c.code
ORDER BY total_expense_cent DESC;
```

### 9.3 按支付渠道统计支出

```sql
SELECT
  payment_channel,
  COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
  COUNT(*) AS transaction_count
FROM transactions
WHERE task_id = :task_id
  AND direction = 'expense'
  AND deleted_at IS NULL
GROUP BY payment_channel
ORDER BY total_expense_cent DESC;
```

### 9.4 按消费平台统计支出

```sql
SELECT
  COALESCE(NULLIF(platform, ''), 'other') AS platform,
  COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
  COUNT(*) AS transaction_count
FROM transactions
WHERE task_id = :task_id
  AND direction = 'expense'
  AND deleted_at IS NULL
GROUP BY COALESCE(NULLIF(platform, ''), 'other')
ORDER BY total_expense_cent DESC;
```

### 9.5 查询疑似重复交易

```sql
SELECT
  dg.id AS duplicate_group_id,
  dg.status AS group_status,
  dg.reason,
  dg.confidence,
  dgi.id AS item_id,
  dgi.match_role,
  dgi.similarity_score,
  dgi.user_decision,
  t.id AS transaction_id,
  t.transaction_time,
  t.amount_cent,
  t.direction,
  t.source,
  t.payment_channel,
  t.merchant,
  t.description
FROM duplicate_groups dg
JOIN duplicate_group_items dgi ON dgi.duplicate_group_id = dg.id
JOIN transactions t ON t.id = dgi.transaction_id
WHERE dg.task_id = :task_id
  AND dg.status = 'open'
  AND dg.deleted_at IS NULL
  AND dgi.deleted_at IS NULL
  AND t.deleted_at IS NULL
ORDER BY dg.created_at DESC, dg.id, t.transaction_time ASC;
```

### 9.6 查询某个任务的交易列表

```sql
SELECT
  t.id,
  t.transaction_time,
  t.direction,
  t.amount_cent,
  t.currency,
  t.source,
  t.payment_channel,
  t.platform,
  t.merchant,
  t.description,
  t.category_id,
  c.name AS category_name,
  t.category_source,
  t.is_duplicate_suspected,
  t.import_file_id,
  i.file_name AS import_file_name
FROM transactions t
JOIN categories c ON c.id = t.category_id
LEFT JOIN import_files i ON i.id = t.import_file_id
WHERE t.task_id = :task_id
  AND t.deleted_at IS NULL
  AND (:start_time IS NULL OR t.transaction_time >= :start_time)
  AND (:end_time IS NULL OR t.transaction_time <= :end_time)
  AND (:category_id IS NULL OR t.category_id = :category_id)
  AND (:source IS NULL OR t.source = :source)
  AND (:payment_channel IS NULL OR t.payment_channel = :payment_channel)
  AND (:platform IS NULL OR t.platform = :platform)
ORDER BY t.transaction_time DESC, t.created_at DESC
LIMIT :limit OFFSET :offset;
```

---

## 10. Flutter/Dart 数据模型字段建议

> 本节只给字段建议，暂不写完整 Dart 代码。

### 10.1 TaskModel

- `String id`
- `String name`
- `DateTime startDate`
- `DateTime endDate`
- `String? note`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.2 ImportFileModel

- `String id`
- `String taskId`
- `TransactionSource source`
- `String fileName`
- `String? filePath`
- `int? fileSizeBytes`
- `String? fileHash`
- `String? mimeType`
- `String? parserName`
- `ImportFileStatus status`
- `int totalRows`
- `int parsedRows`
- `int failedRows`
- `String? errorMessage`
- `DateTime? parsedAt`
- `DateTime? confirmedAt`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.3 CategoryModel

- `String id`
- `String code`
- `String name`
- `String? icon`
- `String? colorHex`
- `int sortOrder`
- `bool isSystem`
- `bool isActive`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.4 TransactionModel

- `String id`
- `String taskId`
- `String? importFileId`
- `String categoryId`
- `TransactionSource source`
- `PaymentChannel paymentChannel`
- `TransactionDirection direction`
- `int amountCent`
- `String currency`
- `DateTime transactionTime`
- `String? merchant`
- `String? platform`
- `String? description`
- `String? rawDescription`
- `String? externalTransactionId`
- `String? transactionFingerprint`
- `CategorySource categorySource`
- `String? categoryRule`
- `bool isDuplicateSuspected`
- `String? rawDataJson`
- `String? note`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.5 DuplicateGroupModel

- `String id`
- `String taskId`
- `DuplicateGroupStatus status`
- `String? reason`
- `String? matchRule`
- `double confidence`
- `int? amountCent`
- `DateTime? representativeTransactionTime`
- `DuplicateResolvedAction resolvedAction`
- `DateTime? resolvedAt`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.6 DuplicateGroupItemModel

- `String id`
- `String duplicateGroupId`
- `String transactionId`
- `DuplicateMatchRole matchRole`
- `double similarityScore`
- `String? matchDetailsJson`
- `DuplicateUserDecision userDecision`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.7 AppSettingModel

- `String id`
- `String key`
- `String? value`
- `AppSettingValueType valueType`
- `DateTime createdAt`
- `DateTime updatedAt`
- `DateTime? deletedAt`

### 10.8 建议的 Dart 枚举

- `ImportFileStatus`
- `TransactionDirection`
- `TransactionSource`
- `PaymentChannel`
- `CategorySource`
- `DuplicateGroupStatus`
- `DuplicateResolvedAction`
- `DuplicateMatchRole`
- `DuplicateUserDecision`
- `AppSettingValueType`

### 10.9 建议的金额处理方式

- 数据层只存 `amountCent`。
- UI 层显示时将 `amountCent / 100` 格式化为金额。
- 不建议在数据库或模型中保存浮点金额。
- 如需进行复杂货币计算，可在领域层封装 `Money` 值对象。
