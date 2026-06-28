class DatabaseConstants {
  const DatabaseConstants._();

  static const String databaseName = 'wheres_my_money.db';
  static const int databaseVersion = 1;
  static const String schemaAssetPath = 'database/schema.sql';

  static const String tasksTable = 'tasks';
  static const String importFilesTable = 'import_files';
  static const String categoriesTable = 'categories';
  static const String transactionsTable = 'transactions';
  static const String duplicateGroupsTable = 'duplicate_groups';
  static const String duplicateGroupItemsTable = 'duplicate_group_items';
  static const String appSettingsTable = 'app_settings';

  static const String defaultCategoryId = 'cat_other';
  static const String largeExpenseThresholdKey = 'large_expense_threshold_cent';
  static const String defaultCurrencyKey = 'default_currency';
}
