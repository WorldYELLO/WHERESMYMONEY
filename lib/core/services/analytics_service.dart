import 'package:sqflite/sqflite.dart';

import '../../data/enums/import_file_status.dart';
import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';
import '../../data/enums/transaction_source.dart';
import '../../data/local/app_database.dart';
import '../../data/local/database_constants.dart';
import '../../data/models/model_map_utils.dart';
import 'analytics_overview.dart';
import 'analytics_result.dart';
import 'category_spending_summary.dart';
import 'channel_spending_summary.dart';
import 'large_expense_item.dart';
import 'platform_spending_summary.dart';
import 'trend_point.dart';

class AnalyticsService {
  AnalyticsService({
    required AppDatabase appDatabase,
  }) : _appDatabase = appDatabase;

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<AnalyticsOverview> getOverview(String taskId) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final transactionWhere = _transactionWhere(
      range,
      column: 'transaction_time',
    );

    final transactionRows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN direction = ? THEN amount_cent ELSE 0 END), 0) AS total_expense_cent,
        COALESCE(SUM(CASE WHEN direction = ? THEN amount_cent ELSE 0 END), 0) AS total_income_cent,
        COUNT(*) AS transaction_count,
        COALESCE(SUM(CASE WHEN direction = ? THEN 1 ELSE 0 END), 0) AS expense_count,
        COALESCE(SUM(CASE WHEN direction = ? THEN 1 ELSE 0 END), 0) AS income_count,
        COALESCE(SUM(CASE WHEN is_duplicate_suspected = 1 THEN 1 ELSE 0 END), 0) AS suspected_duplicate_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND deleted_at IS NULL
        ${transactionWhere.sql}
      ''',
      [
        TransactionDirection.expense.databaseValue,
        TransactionDirection.income.databaseValue,
        TransactionDirection.expense.databaseValue,
        TransactionDirection.income.databaseValue,
        taskId,
        ...transactionWhere.args,
      ],
    );
    final transactionRow = transactionRows.first;
    final totalExpenseCent = transactionRow['total_expense_cent'] as int;
    final totalIncomeCent = transactionRow['total_income_cent'] as int;
    final duplicateWhere = _duplicateGroupWhere(range);

    final duplicateRows = await db.rawQuery(
      '''
      SELECT COUNT(*) AS count
      FROM ${DatabaseConstants.duplicateGroupsTable}
      WHERE task_id = ?
        AND status = 'open'
        AND deleted_at IS NULL
        ${duplicateWhere.sql}
      ''',
      [taskId, ...duplicateWhere.args],
    );

    final importRows = await db.rawQuery(
      '''
      SELECT
        COUNT(*) AS import_file_count,
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0) AS failed_import_file_count,
        COALESCE(SUM(CASE WHEN status = ? THEN 1 ELSE 0 END), 0) AS partial_success_import_file_count,
        COALESCE(SUM(CASE WHEN status IN (?, ?) THEN 1 ELSE 0 END), 0) AS pending_import_file_count
      FROM ${DatabaseConstants.importFilesTable}
      WHERE task_id = ?
        AND deleted_at IS NULL
      ''',
      [
        ImportFileStatus.failed.databaseValue,
        ImportFileStatus.partialSuccess.databaseValue,
        ImportFileStatus.pending.databaseValue,
        ImportFileStatus.parsing.databaseValue,
        taskId,
      ],
    );
    final importRow = importRows.first;

    return AnalyticsOverview(
      totalExpenseCent: totalExpenseCent,
      totalIncomeCent: totalIncomeCent,
      netOutflowCent: totalExpenseCent - totalIncomeCent,
      transactionCount: transactionRow['transaction_count'] as int,
      expenseCount: transactionRow['expense_count'] as int,
      incomeCount: transactionRow['income_count'] as int,
      suspectedDuplicateCount:
          transactionRow['suspected_duplicate_count'] as int,
      unhandledDuplicateGroupCount: duplicateRows.first['count'] as int,
      importFileCount: importRow['import_file_count'] as int,
      failedImportFileCount: importRow['failed_import_file_count'] as int,
      partialSuccessImportFileCount:
          importRow['partial_success_import_file_count'] as int,
      pendingImportFileCount: importRow['pending_import_file_count'] as int,
      taskStartDate: range?.startDate,
      taskEndDate: range?.endDate,
    );
  }

  Future<List<CategorySpendingSummary>> getCategorySpending(
    String taskId,
  ) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final totalExpenseCent = await _totalExpenseCent(db, taskId, range);
    final rangeWhere = _transactionWhere(range, column: 't.transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT
        c.id AS category_id,
        c.name AS category_name,
        c.code AS category_code,
        c.icon AS icon,
        c.color_hex AS color_hex,
        COALESCE(SUM(t.amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable} t
      JOIN ${DatabaseConstants.categoriesTable} c ON c.id = t.category_id
      WHERE t.task_id = ?
        AND t.direction = ?
        AND t.deleted_at IS NULL
        AND c.deleted_at IS NULL
        ${rangeWhere.sql}
      GROUP BY c.id, c.name, c.code, c.icon, c.color_hex
      ORDER BY total_expense_cent DESC
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
    );

    return rows
        .map(
          (row) => CategorySpendingSummary(
            categoryId: row['category_id'] as String,
            categoryName: row['category_name'] as String,
            categoryCode: row['category_code'] as String,
            icon: row['icon'] as String?,
            colorHex: row['color_hex'] as String?,
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
            percentage: _percentage(
              row['total_expense_cent'] as int,
              totalExpenseCent,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<List<ChannelSpendingSummary>> getChannelSpending(String taskId) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final totalExpenseCent = await _totalExpenseCent(db, taskId, range);
    final rangeWhere = _transactionWhere(range, column: 'transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(NULLIF(payment_channel, ''), 'other') AS payment_channel,
        COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = ?
        AND deleted_at IS NULL
        ${rangeWhere.sql}
      GROUP BY COALESCE(NULLIF(payment_channel, ''), 'other')
      ORDER BY total_expense_cent DESC
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
    );

    return rows
        .map(
          (row) => ChannelSpendingSummary(
            paymentChannel: PaymentChannel.fromDatabaseValue(
              row['payment_channel'] as String?,
            ),
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
            percentage: _percentage(
              row['total_expense_cent'] as int,
              totalExpenseCent,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<List<PlatformSpendingSummary>> getPlatformSpending(
      String taskId) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final totalExpenseCent = await _totalExpenseCent(db, taskId, range);
    final rangeWhere = _transactionWhere(range, column: 'transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(NULLIF(platform, ''), 'other') AS platform,
        COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = ?
        AND deleted_at IS NULL
        ${rangeWhere.sql}
      GROUP BY COALESCE(NULLIF(platform, ''), 'other')
      ORDER BY total_expense_cent DESC
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
    );

    return rows
        .map(
          (row) => PlatformSpendingSummary(
            platform: row['platform'] as String,
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
            percentage: _percentage(
              row['total_expense_cent'] as int,
              totalExpenseCent,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<List<TrendPoint>> getDailyExpenseTrend(String taskId) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final rangeWhere = _transactionWhere(range, column: 'transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT
        substr(transaction_time, 1, 10) AS date,
        COALESCE(SUM(amount_cent), 0) AS expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = ?
        AND deleted_at IS NULL
        ${rangeWhere.sql}
      GROUP BY substr(transaction_time, 1, 10)
      ORDER BY date ASC
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
    );

    return rows
        .map(
          (row) => TrendPoint(
            date: row['date'] as String,
            expenseCent: row['expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<TrendPoint>> getMonthlyExpenseTrend(String taskId) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final rangeWhere = _transactionWhere(range, column: 'transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT
        substr(transaction_time, 1, 7) AS month,
        COALESCE(SUM(amount_cent), 0) AS expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = ?
        AND deleted_at IS NULL
        ${rangeWhere.sql}
      GROUP BY substr(transaction_time, 1, 7)
      ORDER BY month ASC
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
    );

    return rows
        .map(
          (row) => TrendPoint(
            month: row['month'] as String,
            expenseCent: row['expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<LargeExpenseItem>> getLargeExpenses(
    String taskId, {
    int thresholdCent = 100000,
  }) async {
    final db = await _db;
    final range = await _taskDateRange(db, taskId);
    final rangeWhere = _transactionWhere(range, column: 't.transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT
        t.id AS transaction_id,
        t.transaction_time,
        t.amount_cent,
        t.merchant,
        t.description,
        t.source,
        t.payment_channel,
        c.name AS category_name
      FROM ${DatabaseConstants.transactionsTable} t
      LEFT JOIN ${DatabaseConstants.categoriesTable} c
        ON c.id = t.category_id AND c.deleted_at IS NULL
      WHERE t.task_id = ?
        AND t.direction = ?
        AND t.amount_cent >= ?
        AND t.deleted_at IS NULL
        ${rangeWhere.sql}
      ORDER BY t.amount_cent DESC, t.transaction_time DESC
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        thresholdCent,
        ...rangeWhere.args,
      ],
    );

    return rows
        .map(
          (row) => LargeExpenseItem(
            transactionId: row['transaction_id'] as String,
            transactionTime: dateTimeFromDb(row['transaction_time']),
            amountCent: row['amount_cent'] as int,
            merchant: row['merchant'] as String?,
            description: row['description'] as String?,
            categoryName: row['category_name'] as String?,
            source:
                TransactionSource.fromDatabaseValue(row['source'] as String?),
            paymentChannel: PaymentChannel.fromDatabaseValue(
              row['payment_channel'] as String?,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<AnalyticsResult> getDashboard(String taskId) async {
    final overview = await getOverview(taskId);
    final categorySummaries = await getCategorySpending(taskId);
    final channelSummaries = await getChannelSpending(taskId);
    final platformSummaries = await getPlatformSpending(taskId);
    final dailyTrend = await getDailyExpenseTrend(taskId);
    final monthlyTrend = await getMonthlyExpenseTrend(taskId);
    final largeExpenses = await getLargeExpenses(taskId);
    final warnings = _buildWarnings(overview);

    return AnalyticsResult(
      overview: overview,
      categorySummaries: categorySummaries,
      channelSummaries: channelSummaries,
      platformSummaries: platformSummaries,
      dailyTrend: dailyTrend,
      monthlyTrend: monthlyTrend,
      largeExpenses: largeExpenses,
      warnings: warnings,
    );
  }

  Future<int> _totalExpenseCent(
    Database db,
    String taskId,
    _TaskDateRange? range,
  ) async {
    final rangeWhere = _transactionWhere(range, column: 'transaction_time');
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount_cent), 0) AS total_expense_cent
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = ?
        AND deleted_at IS NULL
        ${rangeWhere.sql}
      ''',
      [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
    );

    return rows.first['total_expense_cent'] as int;
  }

  Future<_TaskDateRange?> _taskDateRange(Database db, String taskId) async {
    final rows = await db.query(
      DatabaseConstants.tasksTable,
      columns: ['start_date', 'end_date'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [taskId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }

    final startDate = dateOnlyFromDb(rows.first['start_date']);
    final endDate = dateOnlyFromDb(rows.first['end_date']);
    return _TaskDateRange(
      startDate: startDate,
      endDate: endDate,
      startInclusive: DateTime.utc(
        startDate.year,
        startDate.month,
        startDate.day,
      ),
      endExclusive: DateTime.utc(
        endDate.year,
        endDate.month,
        endDate.day,
      ).add(const Duration(days: 1)),
    );
  }

  _SqlClause _transactionWhere(_TaskDateRange? range,
      {required String column}) {
    if (range == null) {
      return const _SqlClause(sql: '', args: []);
    }

    return _SqlClause(
      sql: 'AND $column >= ? AND $column < ?',
      args: [
        dateTimeToDb(range.startInclusive),
        dateTimeToDb(range.endExclusive),
      ],
    );
  }

  _SqlClause _duplicateGroupWhere(_TaskDateRange? range) {
    return _transactionWhere(
      range,
      column: 'representative_transaction_time',
    );
  }

  double _percentage(int amountCent, int totalExpenseCent) {
    if (totalExpenseCent == 0) {
      return 0;
    }

    return amountCent / totalExpenseCent;
  }

  List<String> _buildWarnings(AnalyticsOverview overview) {
    final warnings = <String>[];

    if (overview.unhandledDuplicateGroupCount > 0) {
      warnings.add(
        '存在 ${overview.unhandledDuplicateGroupCount} 组未处理的疑似重复交易，统计结果可能偏高。',
      );
    }
    if (overview.failedImportFileCount > 0) {
      warnings.add('有 ${overview.failedImportFileCount} 个账单文件解析失败。');
    }
    if (overview.transactionCount == 0) {
      warnings.add('当前任务暂无交易数据。');
    }
    if (overview.totalExpenseCent == 0) {
      warnings.add('暂无支出数据，分类和趋势统计为空。');
    }

    return warnings;
  }
}

class _TaskDateRange {
  const _TaskDateRange({
    required this.startDate,
    required this.endDate,
    required this.startInclusive,
    required this.endExclusive,
  });

  final DateTime startDate;
  final DateTime endDate;
  final DateTime startInclusive;
  final DateTime endExclusive;
}

class _SqlClause {
  const _SqlClause({
    required this.sql,
    required this.args,
  });

  final String sql;
  final List<Object?> args;
}
