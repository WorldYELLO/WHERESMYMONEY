import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/data/dao/category_dao.dart';
import 'package:wheres_my_money/data/dao/statistics_dao.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/dao/transaction_dao.dart';
import 'package:wheres_my_money/data/enums/category_source.dart';
import 'package:wheres_my_money/data/enums/payment_channel.dart';
import 'package:wheres_my_money/data/enums/transaction_direction.dart';
import 'package:wheres_my_money/data/enums/transaction_source.dart';
import 'package:wheres_my_money/data/local/app_database.dart';
import 'package:wheres_my_money/data/models/task_model.dart';
import 'package:wheres_my_money/data/models/transaction_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late TaskDao taskDao;
  late CategoryDao categoryDao;
  late TransactionDao transactionDao;
  late StatisticsDao statisticsDao;

  setUp(() {
    final schemaSql = File('database/schema.sql').readAsStringSync();
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      schemaSql: schemaSql,
    );
    taskDao = TaskDao(appDatabase);
    categoryDao = CategoryDao(appDatabase);
    transactionDao = TransactionDao(appDatabase);
    statisticsDao = StatisticsDao(appDatabase);
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('initializes database and default categories', () async {
    final db = await appDatabase.database;
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'tasks'",
    );
    final categories = await categoryDao.findAllActive();
    final defaultOther = await categoryDao.findDefaultOther();

    expect(tables, isNotEmpty);
    expect(categories.length, 9);
    expect(categories.first.name, '餐饮');
    expect(defaultOther, isNotNull);
    expect(defaultOther!.id, 'cat_other');
  });

  test('creates manual transaction and excludes it after soft delete', () async {
    final now = DateTime.utc(2026, 6, 27, 8);
    final task = TaskModel(
      id: 'task_test_1',
      name: '2026 年 6 月消费复盘',
      startDate: DateTime(2026, 6),
      endDate: DateTime(2026, 6, 30),
      createdAt: now,
      updatedAt: now,
    );

    await taskDao.create(task);

    final transaction = TransactionModel(
      id: 'tx_manual_1',
      taskId: task.id,
      categoryId: 'cat_food',
      source: TransactionSource.manual,
      paymentChannel: PaymentChannel.cash,
      direction: TransactionDirection.expense,
      amountCent: 1234,
      currency: 'CNY',
      transactionTime: DateTime.utc(2026, 6, 10, 12),
      merchant: '午餐',
      platform: 'offline',
      description: '手动记录午餐',
      categorySource: CategorySource.manual,
      isDuplicateSuspected: false,
      createdAt: now,
      updatedAt: now,
    );

    await transactionDao.create(transaction);

    final summary = await statisticsDao.getCashFlowSummary(task.id);
    expect(summary.totalExpenseCent, 1234);
    expect(summary.totalIncomeCent, 0);
    expect(summary.netOutflowCent, 1234);

    await transactionDao.softDelete(transaction.id);

    final summaryAfterDelete = await statisticsDao.getCashFlowSummary(task.id);
    expect(summaryAfterDelete.totalExpenseCent, 0);
    expect(summaryAfterDelete.totalIncomeCent, 0);
    expect(summaryAfterDelete.netOutflowCent, 0);
  });
}
