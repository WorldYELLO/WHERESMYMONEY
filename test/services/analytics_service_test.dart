import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/core/services/analytics_service.dart';
import 'package:wheres_my_money/data/dao/import_file_dao.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/dao/transaction_dao.dart';
import 'package:wheres_my_money/data/enums/category_source.dart';
import 'package:wheres_my_money/data/enums/duplicate_group_status.dart';
import 'package:wheres_my_money/data/enums/duplicate_resolved_action.dart';
import 'package:wheres_my_money/data/enums/import_file_status.dart';
import 'package:wheres_my_money/data/enums/payment_channel.dart';
import 'package:wheres_my_money/data/enums/transaction_direction.dart';
import 'package:wheres_my_money/data/enums/transaction_source.dart';
import 'package:wheres_my_money/data/local/app_database.dart';
import 'package:wheres_my_money/data/local/database_constants.dart';
import 'package:wheres_my_money/data/models/import_file_model.dart';
import 'package:wheres_my_money/data/models/task_model.dart';
import 'package:wheres_my_money/data/models/transaction_model.dart';

late AppDatabase appDatabase;
late TaskDao taskDao;
late ImportFileDao importFileDao;
late TransactionDao transactionDao;
late AnalyticsService analyticsService;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  setUp(() async {
    final schemaSql = File('database/schema.sql').readAsStringSync();
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      schemaSql: schemaSql,
    );
    taskDao = TaskDao(appDatabase);
    importFileDao = ImportFileDao(appDatabase);
    transactionDao = TransactionDao(appDatabase);
    analyticsService = AnalyticsService(appDatabase: appDatabase);

    await taskDao.create(
      TaskModel(
        id: 'task_1',
        name: 'analytics test',
        startDate: DateTime(2026, 6),
        endDate: DateTime(2026, 6, 30),
        createdAt: _now,
        updatedAt: _now,
      ),
    );
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('overview calculates expense income and net outflow correctly',
      () async {
    await _seedAnalyticsTransactions();

    final overview = await analyticsService.getOverview('task_1');

    expect(overview.totalExpenseCent, 10000);
    expect(overview.totalIncomeCent, 7000);
    expect(overview.netOutflowCent, 3000);
    expect(overview.transactionCount, 5);
    expect(overview.expenseCount, 3);
    expect(overview.incomeCount, 1);
  });

  test('transfer and soft deleted transactions are excluded from money stats',
      () async {
    await _seedAnalyticsTransactions();

    final overview = await analyticsService.getOverview('task_1');
    final dailyTrend = await analyticsService.getDailyExpenseTrend('task_1');

    expect(overview.totalExpenseCent, 10000);
    expect(overview.totalIncomeCent, 7000);
    expect(
      dailyTrend.fold<int>(0, (sum, point) => sum + point.expenseCent),
      10000,
    );
  });

  test('category spending amount and percentage are correct', () async {
    await _seedAnalyticsTransactions();

    final categories = await analyticsService.getCategorySpending('task_1');
    final food = categories.firstWhere((item) => item.categoryId == 'cat_food');
    final transport = categories.firstWhere(
      (item) => item.categoryId == 'cat_transport',
    );

    expect(food.totalExpenseCent, 5000);
    expect(food.transactionCount, 1);
    expect(food.percentage, closeTo(0.5, 0.0001));
    expect(food.categoryName, '餐饮');
    expect(transport.totalExpenseCent, 3000);
    expect(transport.percentage, closeTo(0.3, 0.0001));
  });

  test('payment channel and platform spending are correct', () async {
    await _seedAnalyticsTransactions();

    final channels = await analyticsService.getChannelSpending('task_1');
    final platforms = await analyticsService.getPlatformSpending('task_1');

    expect(
      channels
          .firstWhere((item) => item.paymentChannel == PaymentChannel.wechat)
          .totalExpenseCent,
      5000,
    );
    expect(
      platforms
          .firstWhere((item) => item.platform == 'taobao')
          .totalExpenseCent,
      2000,
    );
  });

  test('daily and monthly trends are grouped correctly', () async {
    await _seedAnalyticsTransactions();

    final daily = await analyticsService.getDailyExpenseTrend('task_1');
    final monthly = await analyticsService.getMonthlyExpenseTrend('task_1');

    expect(daily, hasLength(2));
    expect(daily[0].date, '2026-06-01');
    expect(daily[0].expenseCent, 8000);
    expect(monthly, hasLength(1));
    expect(monthly[0].month, '2026-06');
    expect(monthly[0].expenseCent, 10000);
  });

  test('task date range excludes imported transactions outside review period',
      () async {
    await _seedAnalyticsTransactions();

    final dashboard = await analyticsService.getDashboard('task_1');

    expect(dashboard.overview.totalExpenseCent, 10000);
    expect(dashboard.overview.totalIncomeCent, 7000);
    expect(dashboard.dailyTrend.map((point) => point.date),
        isNot(contains('2026-05-31')));
    expect(dashboard.monthlyTrend.map((point) => point.month),
        isNot(contains('2026-05')));
    expect(
      dashboard.categorySummaries
          .where((item) => item.totalExpenseCent >= 999999)
          .toList(),
      isEmpty,
    );
  });

  test('large expenses are filtered by threshold', () async {
    await _seedAnalyticsTransactions();

    final largeExpenses = await analyticsService.getLargeExpenses(
      'task_1',
      thresholdCent: 4000,
    );

    expect(largeExpenses, hasLength(1));
    expect(largeExpenses.first.transactionId, 'tx_food');
    expect(largeExpenses.first.amountCent, 5000);
    expect(largeExpenses.first.categoryName, '餐饮');
  });

  test('open duplicate group and failed import file produce warnings',
      () async {
    await _seedAnalyticsTransactions();
    await _createImportFile(
      id: 'import_failed',
      status: ImportFileStatus.failed,
    );
    await _createOpenDuplicateGroup('dup_1');

    final dashboard = await analyticsService.getDashboard('task_1');

    expect(dashboard.overview.failedImportFileCount, 1);
    expect(dashboard.overview.unhandledDuplicateGroupCount, 1);
    expect(
      dashboard.warnings,
      contains('存在 1 组未处理的疑似重复交易，统计结果可能偏高。'),
    );
    expect(dashboard.warnings, contains('有 1 个账单文件解析失败。'));
  });

  test('empty task produces empty data warnings', () async {
    final dashboard = await analyticsService.getDashboard('task_1');

    expect(dashboard.overview.transactionCount, 0);
    expect(dashboard.categorySummaries, isEmpty);
    expect(dashboard.dailyTrend, isEmpty);
    expect(dashboard.warnings, contains('当前任务暂无交易数据。'));
    expect(dashboard.warnings, contains('暂无支出数据，分类和趋势统计为空。'));
  });

  test('dashboard returns all homepage analytics data', () async {
    await _seedAnalyticsTransactions();

    final dashboard = await analyticsService.getDashboard('task_1');

    expect(dashboard.overview.totalExpenseCent, 10000);
    expect(dashboard.categorySummaries, isNotEmpty);
    expect(dashboard.channelSummaries, isNotEmpty);
    expect(dashboard.platformSummaries, isNotEmpty);
    expect(dashboard.dailyTrend, isNotEmpty);
    expect(dashboard.monthlyTrend, isNotEmpty);
    expect(dashboard.largeExpenses, isEmpty);
    expect(dashboard.warnings, isEmpty);
  });
}

Future<void> _seedAnalyticsTransactions() async {
  await _createTransaction(
    id: 'tx_food',
    categoryId: 'cat_food',
    paymentChannel: PaymentChannel.wechat,
    amountCent: 5000,
    transactionTime: DateTime.utc(2026, 6, 1, 12),
    merchant: '美团外卖',
    platform: 'meituan',
    description: '午餐',
  );
  await _createTransaction(
    id: 'tx_transport',
    categoryId: 'cat_transport',
    paymentChannel: PaymentChannel.bankCard,
    amountCent: 3000,
    transactionTime: DateTime.utc(2026, 6, 1, 18),
    merchant: '滴滴出行',
    platform: 'didi',
    description: '打车',
  );
  await _createTransaction(
    id: 'tx_shopping',
    categoryId: 'cat_shopping',
    paymentChannel: PaymentChannel.cash,
    amountCent: 2000,
    transactionTime: DateTime.utc(2026, 6, 2, 10),
    merchant: '淘宝',
    platform: 'taobao',
    description: '配件',
  );
  await _createTransaction(
    id: 'tx_income',
    direction: TransactionDirection.income,
    categoryId: 'cat_other',
    paymentChannel: PaymentChannel.bankCard,
    amountCent: 7000,
    transactionTime: DateTime.utc(2026, 6, 5, 9),
    merchant: '工资',
    platform: 'bank',
    description: '收入',
  );
  await _createTransaction(
    id: 'tx_transfer',
    direction: TransactionDirection.transfer,
    categoryId: 'cat_transfer',
    paymentChannel: PaymentChannel.alipay,
    amountCent: 999999,
    transactionTime: DateTime.utc(2026, 6, 6, 9),
    merchant: '朋友',
    platform: 'other',
    description: '转账',
  );
  await _createTransaction(
    id: 'tx_may_expense',
    categoryId: 'cat_shopping',
    paymentChannel: PaymentChannel.alipay,
    amountCent: 999999,
    transactionTime: DateTime.utc(2026, 5, 31, 22),
    merchant: '五月淘宝',
    platform: 'taobao',
    description: '不属于六月复盘',
  );
  await _createTransaction(
    id: 'tx_may_income',
    direction: TransactionDirection.income,
    categoryId: 'cat_other',
    paymentChannel: PaymentChannel.bankCard,
    amountCent: 888888,
    transactionTime: DateTime.utc(2026, 5, 31, 9),
    merchant: '五月收入',
    platform: 'bank',
    description: '不属于六月复盘',
  );
  await _createTransaction(
    id: 'tx_deleted',
    categoryId: 'cat_food',
    paymentChannel: PaymentChannel.wechat,
    amountCent: 100000,
    transactionTime: DateTime.utc(2026, 6, 7, 9),
    merchant: '已删除',
    platform: 'meituan',
    description: '不应统计',
  );
  await transactionDao.softDelete('tx_deleted');
}

Future<void> _createTransaction({
  required String id,
  TransactionDirection direction = TransactionDirection.expense,
  required String categoryId,
  required PaymentChannel paymentChannel,
  required int amountCent,
  required DateTime transactionTime,
  required String merchant,
  required String platform,
  required String description,
}) async {
  await transactionDao.create(
    TransactionModel(
      id: id,
      taskId: 'task_1',
      categoryId: categoryId,
      source: TransactionSource.manual,
      paymentChannel: paymentChannel,
      direction: direction,
      amountCent: amountCent,
      currency: 'CNY',
      transactionTime: transactionTime,
      merchant: merchant,
      platform: platform,
      description: description,
      rawDescription: description,
      transactionFingerprint: id,
      categorySource: CategorySource.manual,
      isDuplicateSuspected: false,
      createdAt: _now,
      updatedAt: _now,
    ),
  );
}

Future<void> _createImportFile({
  required String id,
  required ImportFileStatus status,
}) async {
  await importFileDao.create(
    ImportFileModel(
      id: id,
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: '$id.csv',
      status: status,
      totalRows: 0,
      parsedRows: 0,
      failedRows: 0,
      createdAt: _now,
      updatedAt: _now,
    ),
  );
}

Future<void> _createOpenDuplicateGroup(String id) async {
  final db = await appDatabase.database;
  await db.insert(DatabaseConstants.duplicateGroupsTable, {
    'id': id,
    'task_id': 'task_1',
    'status': DuplicateGroupStatus.open.databaseValue,
    'reason': 'test duplicate',
    'match_rule': 'test',
    'confidence': 0.8,
    'amount_cent': 5000,
    'representative_transaction_time': _now.toIso8601String(),
    'resolved_action': DuplicateResolvedAction.none.databaseValue,
    'created_at': _now.toIso8601String(),
    'updated_at': _now.toIso8601String(),
  });
}

final _now = DateTime.utc(2026, 6, 28);
