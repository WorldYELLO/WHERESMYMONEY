import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/core/services/analytics_service.dart';
import 'package:wheres_my_money/core/services/duplicate_detection_service.dart';
import 'package:wheres_my_money/core/services/import_service.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/dao/transaction_dao.dart';
import 'package:wheres_my_money/data/enums/import_file_status.dart';
import 'package:wheres_my_money/data/enums/payment_channel.dart';
import 'package:wheres_my_money/data/enums/transaction_source.dart';
import 'package:wheres_my_money/data/local/app_database.dart';
import 'package:wheres_my_money/data/local/database_constants.dart';
import 'package:wheres_my_money/data/models/task_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late TaskDao taskDao;
  late TransactionDao transactionDao;
  late ImportService importService;
  late DuplicateDetectionService duplicateDetectionService;
  late AnalyticsService analyticsService;
  late int idCounter;

  String nextId(String prefix) {
    idCounter += 1;
    return '${prefix}_$idCounter';
  }

  setUp(() async {
    idCounter = 0;
    final schemaSql = File('database/schema.sql').readAsStringSync();
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      schemaSql: schemaSql,
    );
    taskDao = TaskDao(appDatabase);
    transactionDao = TransactionDao(appDatabase);
    importService = ImportService(
      appDatabase: appDatabase,
      idGenerator: nextId,
    );
    duplicateDetectionService = DuplicateDetectionService(
      appDatabase: appDatabase,
      idGenerator: nextId,
    );
    analyticsService = AnalyticsService(appDatabase: appDatabase);
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('full import duplicate detection and analytics flow works end to end',
      () async {
    await taskDao.create(
      TaskModel(
        id: 'task_e2e',
        name: '2026 年 6 月消费复盘',
        startDate: DateTime(2026, 6),
        endDate: DateTime(2026, 6, 30),
        createdAt: DateTime.utc(2026, 6, 28),
        updatedAt: DateTime.utc(2026, 6, 28),
      ),
    );

    final wechatImport = await importService.importBill(
      taskId: 'task_e2e',
      source: TransactionSource.wechat,
      fileName: 'wechat_sample.csv',
      fileContent: _wechatSampleBill,
    );
    final alipayImport = await importService.importBill(
      taskId: 'task_e2e',
      source: TransactionSource.alipay,
      fileName: 'alipay_sample.csv',
      fileContent: _alipaySampleBill,
    );
    final bankImport = await importService.importBill(
      taskId: 'task_e2e',
      source: TransactionSource.bank,
      fileName: 'bank_sample.csv',
      fileContent: _bankSampleBill,
    );

    expect(wechatImport.success, isTrue);
    expect(alipayImport.success, isTrue);
    expect(bankImport.success, isTrue);
    expect(wechatImport.status, ImportFileStatus.parsed);
    expect(alipayImport.status, ImportFileStatus.parsed);
    expect(bankImport.status, ImportFileStatus.parsed);

    final transactions = await transactionDao.findByTaskId(
      'task_e2e',
      limit: 50,
    );
    expect(transactions, hasLength(10));
    expect(
      transactions.where((tx) => tx.categoryId == 'cat_food'),
      hasLength(2),
    );
    expect(
      transactions.where((tx) => tx.categoryId == 'cat_transport'),
      hasLength(1),
    );
    expect(
      transactions.where((tx) => tx.categoryId == 'cat_shopping'),
      hasLength(3),
    );

    final detectionResult =
        await duplicateDetectionService.detectForTask('task_e2e');
    expect(detectionResult.success, isTrue);
    expect(detectionResult.createdGroups, 1);
    expect(detectionResult.createdItems, 2);

    final dashboard = await analyticsService.getDashboard('task_e2e');
    expect(dashboard.overview.transactionCount, 10);
    expect(dashboard.overview.expenseCount, 6);
    expect(dashboard.overview.incomeCount, 2);
    expect(dashboard.overview.importFileCount, 3);
    expect(dashboard.overview.totalExpenseCent, 151630);
    expect(dashboard.overview.totalIncomeCent, 310000);
    expect(dashboard.overview.netOutflowCent, -158370);
    expect(dashboard.overview.unhandledDuplicateGroupCount, 1);
    expect(
      dashboard.warnings,
      contains('存在 1 组未处理的疑似重复交易，统计结果可能偏高。'),
    );

    final food = dashboard.categorySummaries.firstWhere(
      (summary) => summary.categoryId == 'cat_food',
    );
    final transport = dashboard.categorySummaries.firstWhere(
      (summary) => summary.categoryId == 'cat_transport',
    );
    final shopping = dashboard.categorySummaries.firstWhere(
      (summary) => summary.categoryId == 'cat_shopping',
    );
    expect(food.totalExpenseCent, 5050);
    expect(transport.totalExpenseCent, 600);
    expect(shopping.totalExpenseCent, 145980);

    final wechat = dashboard.channelSummaries.firstWhere(
      (summary) => summary.paymentChannel == PaymentChannel.wechat,
    );
    final alipay = dashboard.channelSummaries.firstWhere(
      (summary) => summary.paymentChannel == PaymentChannel.alipay,
    );
    final bankCard = dashboard.channelSummaries.firstWhere(
      (summary) => summary.paymentChannel == PaymentChannel.bankCard,
    );
    expect(wechat.totalExpenseCent, 2400);
    expect(alipay.totalExpenseCent, 16240);
    expect(bankCard.totalExpenseCent, 132990);

    expect(dashboard.dailyTrend, isNotEmpty);
    expect(dashboard.monthlyTrend.single.month, '2026-06');
    expect(dashboard.largeExpenses.single.amountCent, 120000);

    final bankDuplicate = transactions.firstWhere(
      (tx) =>
          tx.source == TransactionSource.bank &&
          tx.amountCent == 12990 &&
          tx.platform == 'taobao',
    );
    final groupId = await _firstDuplicateGroupId(appDatabase);
    await duplicateDetectionService.deleteSelected(
      groupId,
      transactionIds: [bankDuplicate.id],
    );

    final dashboardAfterDelete =
        await analyticsService.getDashboard('task_e2e');
    expect(dashboardAfterDelete.overview.totalExpenseCent, 138640);
    expect(dashboardAfterDelete.overview.totalIncomeCent, 310000);
    expect(dashboardAfterDelete.overview.netOutflowCent, -171360);
    expect(dashboardAfterDelete.overview.unhandledDuplicateGroupCount, 0);
    expect(
      dashboardAfterDelete.warnings.any((warning) => warning.contains('疑似重复')),
      isFalse,
    );
  });
}

Future<String> _firstDuplicateGroupId(AppDatabase appDatabase) async {
  final db = await appDatabase.database;
  final rows = await db.query(
    DatabaseConstants.duplicateGroupsTable,
    columns: ['id'],
    orderBy: 'created_at ASC',
    limit: 1,
  );
  return rows.first['id'] as String;
}

const _wechatSampleBill = '''
微信支付账单明细
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-06-01 09:00:00,商户消费,一点点奶茶,奶茶,支出,18.00,零钱,支付成功,wx_milk_tea,,奶茶
2026-06-01 09:30:00,商户消费,城市地铁,地铁出行,支出,6.00,零钱,支付成功,wx_subway,,地铁
2026-06-05 10:00:00,转账收款,朋友A,转账,收入,100.00,零钱,支付成功,wx_income,,还款
2026-06-06 11:00:00,转账,朋友B,转账,/,50.00,零钱,支付成功,wx_transfer,,转账
''';

const _alipaySampleBill = '''
支付宝交易记录明细查询
交易号,商家订单号,交易创建时间,付款时间,最近修改时间,交易来源地,类型,交易对方,商品名称,金额（元）,收/支,交易状态,服务费（元）,成功退款（元）,备注,资金状态
ali_taobao,order_taobao,2026-06-02 10:00:00,2026-06-02 10:00:00,2026-06-02 10:00:00,,消费,淘宝官方店,淘宝购物,129.90,支出,交易成功,0,0,夏季衣服,
ali_meituan,order_meituan,2026-06-03 12:00:00,2026-06-03 12:00:00,2026-06-03 12:00:00,,消费,美团外卖,午餐外卖,32.50,支出,交易成功,0,0,午餐,
ali_transfer,order_transfer,2026-06-04 12:00:00,2026-06-04 12:00:00,2026-06-04 12:00:00,,转账,朋友C,转账,200.00,支出,交易成功,0,0,转账,
''';

const _bankSampleBill = '''
transaction_time,amount,direction,merchant,payment_channel,platform,category,description,external_transaction_id
2026-06-02 10:06:00,129.90,expense,支付宝扣款,bank_card,taobao,,淘宝官方店 淘宝购物扣款,bank_taobao
2026-06-15 14:00:00,1200.00,expense,家电商场,bank_card,offline,购物,洗衣机,bank_large
2026-06-28 09:00:00,3000.00,income,公司,bank_card,bank,,工资,bank_income
''';
