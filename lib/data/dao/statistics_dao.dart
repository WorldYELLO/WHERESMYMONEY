import 'package:sqflite/sqflite.dart';

import '../enums/payment_channel.dart';
import '../local/app_database.dart';
import '../local/database_constants.dart';
import '../models/transaction_model.dart';

class CashFlowSummary {
  const CashFlowSummary({
    required this.totalExpenseCent,
    required this.totalIncomeCent,
    required this.netOutflowCent,
  });

  final int totalExpenseCent;
  final int totalIncomeCent;
  final int netOutflowCent;
}

class CategoryExpenseSummary {
  const CategoryExpenseSummary({
    required this.categoryId,
    required this.categoryCode,
    required this.categoryName,
    required this.totalExpenseCent,
    required this.transactionCount,
  });

  final String categoryId;
  final String categoryCode;
  final String categoryName;
  final int totalExpenseCent;
  final int transactionCount;
}

class PaymentChannelExpenseSummary {
  const PaymentChannelExpenseSummary({
    required this.paymentChannel,
    required this.totalExpenseCent,
    required this.transactionCount,
  });

  final PaymentChannel paymentChannel;
  final int totalExpenseCent;
  final int transactionCount;
}

class PlatformExpenseSummary {
  const PlatformExpenseSummary({
    required this.platform,
    required this.totalExpenseCent,
    required this.transactionCount,
  });

  final String platform;
  final int totalExpenseCent;
  final int transactionCount;
}

class DailyExpenseTrendPoint {
  const DailyExpenseTrendPoint({
    required this.date,
    required this.totalExpenseCent,
    required this.transactionCount,
  });

  final String date;
  final int totalExpenseCent;
  final int transactionCount;
}

class StatisticsDao {
  StatisticsDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<CashFlowSummary> getCashFlowSummary(String taskId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      WITH summary AS (
        SELECT
          COALESCE(SUM(CASE WHEN direction = 'expense' THEN amount_cent ELSE 0 END), 0) AS total_expense_cent,
          COALESCE(SUM(CASE WHEN direction = 'income' THEN amount_cent ELSE 0 END), 0) AS total_income_cent
        FROM ${DatabaseConstants.transactionsTable}
        WHERE task_id = ?
          AND deleted_at IS NULL
      )
      SELECT
        total_expense_cent,
        total_income_cent,
        total_expense_cent - total_income_cent AS net_outflow_cent
      FROM summary
      ''',
      [taskId],
    );

    final row = rows.first;
    return CashFlowSummary(
      totalExpenseCent: row['total_expense_cent'] as int,
      totalIncomeCent: row['total_income_cent'] as int,
      netOutflowCent: row['net_outflow_cent'] as int,
    );
  }

  Future<List<CategoryExpenseSummary>> getExpenseByCategory(
    String taskId,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT
        c.id AS category_id,
        c.name AS category_name,
        c.code AS category_code,
        COALESCE(SUM(t.amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable} t
      JOIN ${DatabaseConstants.categoriesTable} c ON c.id = t.category_id
      WHERE t.task_id = ?
        AND t.direction = 'expense'
        AND t.deleted_at IS NULL
        AND c.deleted_at IS NULL
      GROUP BY c.id, c.name, c.code
      ORDER BY total_expense_cent DESC
      ''',
      [taskId],
    );

    return rows
        .map(
          (row) => CategoryExpenseSummary(
            categoryId: row['category_id'] as String,
            categoryCode: row['category_code'] as String,
            categoryName: row['category_name'] as String,
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<PaymentChannelExpenseSummary>> getExpenseByPaymentChannel(
    String taskId,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT
        payment_channel,
        COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = 'expense'
        AND deleted_at IS NULL
      GROUP BY payment_channel
      ORDER BY total_expense_cent DESC
      ''',
      [taskId],
    );

    return rows
        .map(
          (row) => PaymentChannelExpenseSummary(
            paymentChannel: PaymentChannel.fromDatabaseValue(
              row['payment_channel'] as String?,
            ),
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<PlatformExpenseSummary>> getExpenseByPlatform(
    String taskId,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(NULLIF(platform, ''), 'other') AS platform,
        COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = 'expense'
        AND deleted_at IS NULL
      GROUP BY COALESCE(NULLIF(platform, ''), 'other')
      ORDER BY total_expense_cent DESC
      ''',
      [taskId],
    );

    return rows
        .map(
          (row) => PlatformExpenseSummary(
            platform: row['platform'] as String,
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<DailyExpenseTrendPoint>> getDailyExpenseTrend(
    String taskId,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT
        substr(transaction_time, 1, 10) AS date,
        COALESCE(SUM(amount_cent), 0) AS total_expense_cent,
        COUNT(*) AS transaction_count
      FROM ${DatabaseConstants.transactionsTable}
      WHERE task_id = ?
        AND direction = 'expense'
        AND deleted_at IS NULL
      GROUP BY substr(transaction_time, 1, 10)
      ORDER BY date ASC
      ''',
      [taskId],
    );

    return rows
        .map(
          (row) => DailyExpenseTrendPoint(
            date: row['date'] as String,
            totalExpenseCent: row['total_expense_cent'] as int,
            transactionCount: row['transaction_count'] as int,
          ),
        )
        .toList(growable: false);
  }

  Future<List<TransactionModel>> findLargeExpenses(
    String taskId, {
    required int thresholdCent,
    int limit = 20,
  }) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.transactionsTable,
      where: '''
        task_id = ?
        AND direction = 'expense'
        AND amount_cent >= ?
        AND deleted_at IS NULL
      ''',
      whereArgs: [taskId, thresholdCent],
      orderBy: 'amount_cent DESC, transaction_time DESC',
      limit: limit,
    );

    return rows.map(TransactionModel.fromMap).toList(growable: false);
  }
}
