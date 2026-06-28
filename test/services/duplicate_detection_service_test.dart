import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/core/services/duplicate_detection_service.dart';
import 'package:wheres_my_money/data/dao/duplicate_dao.dart';
import 'package:wheres_my_money/data/dao/import_file_dao.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/dao/transaction_dao.dart';
import 'package:wheres_my_money/data/enums/category_source.dart';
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
late DuplicateDao duplicateDao;
late DuplicateDetectionService service;
late int idCounter;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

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
    importFileDao = ImportFileDao(appDatabase);
    transactionDao = TransactionDao(appDatabase);
    duplicateDao = DuplicateDao(appDatabase);
    service = DuplicateDetectionService(
      appDatabase: appDatabase,
      idGenerator: nextId,
    );

    await taskDao.create(
      TaskModel(
        id: 'task_1',
        name: 'duplicate test',
        startDate: DateTime(2026, 6),
        endDate: DateTime(2026, 6, 30),
        createdAt: _now,
        updatedAt: _now,
      ),
    );
    await _createImportFile('import_alipay', TransactionSource.alipay);
    await _createImportFile('import_bank', TransactionSource.bank);
    await _createImportFile('import_wechat', TransactionSource.wechat);
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('commerce order and payment deduction creates duplicate group',
      () async {
    await _createTransaction(
      id: 'tx_a',
      source: TransactionSource.wechat,
      importFileId: 'import_wechat',
      amountCent: 8800,
      time: DateTime.utc(2026, 6, 1, 10),
      merchant: '美团外卖',
      description: '午餐',
      platform: 'meituan',
      externalTransactionId: 'same_order',
    );
    await _createTransaction(
      id: 'tx_b',
      source: TransactionSource.bank,
      importFileId: 'import_bank',
      amountCent: 8800,
      time: DateTime.utc(2026, 6, 1, 10, 5),
      merchant: '银行卡扣款',
      description: '美团外卖午餐',
      platform: 'meituan',
      externalTransactionId: 'same_order',
    );

    final result = await service.detectForTask('task_1');
    final groups = await duplicateDao.findOpenByTaskId('task_1');

    expect(result.success, isTrue);
    expect(result.createdGroups, 1);
    expect(groups.single.group.matchRule,
        'commerce_platform_payment.amount_time_counterparty');
  });

  test('same source same amount does not create duplicate group', () async {
    await _createTransaction(
      id: 'tx_a',
      source: TransactionSource.wechat,
      importFileId: 'import_wechat',
      amountCent: 3250,
      time: DateTime.utc(2026, 6, 3, 12),
      merchant: '美团外卖',
      description: '午餐外卖',
      platform: 'meituan',
    );
    await _createTransaction(
      id: 'tx_b',
      source: TransactionSource.wechat,
      importFileId: 'import_wechat',
      amountCent: 3250,
      time: DateTime.utc(2026, 6, 3, 12, 5),
      merchant: '美团外卖平台',
      description: '午餐外卖订单',
      platform: 'meituan',
    );

    final result = await service.detectForTask('task_1');

    expect(result.success, isTrue);
    expect(result.createdGroups, 0);
  });

  test('near amount within ten minutes and similar counterparty is suspected',
      () async {
    await _createTransaction(
      id: 'tx_alipay',
      source: TransactionSource.alipay,
      importFileId: 'import_alipay',
      amountCent: 12990,
      time: DateTime.utc(2026, 6, 2, 10),
      merchant: '淘宝官方店',
      description: '淘宝购物',
      platform: 'taobao',
    );
    await _createTransaction(
      id: 'tx_bank',
      source: TransactionSource.bank,
      importFileId: 'import_bank',
      amountCent: 13050,
      time: DateTime.utc(2026, 6, 2, 10, 6),
      merchant: '支付宝扣款',
      description: '淘宝官方店 淘宝购物扣款',
      platform: 'taobao',
    );

    final result = await service.detectForTask('task_1');

    expect(result.success, isTrue);
    expect(result.createdGroups, 1);
  });

  test('income transfer soft deleted and zero amount transactions are ignored',
      () async {
    await _createTransaction(
      id: 'tx_income',
      direction: TransactionDirection.income,
      amountCent: 1000,
      time: DateTime.utc(2026, 6, 1),
      merchant: '公司',
      description: '工资',
    );
    await _createTransaction(
      id: 'tx_transfer',
      direction: TransactionDirection.transfer,
      amountCent: 1000,
      time: DateTime.utc(2026, 6, 1),
      merchant: '朋友',
      description: '转账',
    );
    await _createTransaction(
      id: 'tx_zero',
      amountCent: 0,
      time: DateTime.utc(2026, 6, 1),
      merchant: '零元',
      description: '零元交易',
    );
    await _createTransaction(
      id: 'tx_deleted_a',
      amountCent: 500,
      time: DateTime.utc(2026, 6, 1),
      merchant: '已删除',
      description: '重复',
    );
    await _createTransaction(
      id: 'tx_deleted_b',
      amountCent: 500,
      time: DateTime.utc(2026, 6, 1),
      merchant: '已删除',
      description: '重复',
    );
    await transactionDao.softDelete('tx_deleted_b');

    final result = await service.detectForTask('task_1');

    expect(result.success, isTrue);
    expect(result.createdGroups, 0);
  });

  test('transactions outside task date range are ignored', () async {
    await _createTransaction(
      id: 'tx_may_order',
      source: TransactionSource.alipay,
      importFileId: 'import_alipay',
      amountCent: 12990,
      time: DateTime.utc(2026, 5, 30, 10),
      merchant: '淘宝官方店',
      description: '淘宝购物',
      platform: 'taobao',
    );
    await _createTransaction(
      id: 'tx_may_payment',
      source: TransactionSource.bank,
      importFileId: 'import_bank',
      amountCent: 12990,
      time: DateTime.utc(2026, 5, 30, 10, 5),
      merchant: '银行卡扣款',
      description: '淘宝官方店 淘宝购物扣款',
      platform: 'taobao',
    );

    final result = await service.detectForTask('task_1');

    expect(result.success, isTrue);
    expect(result.scannedTransactions, 0);
    expect(result.createdGroups, 0);
  });

  test('running detection twice does not duplicate the same pair', () async {
    await _createTransaction(
      id: 'tx_a',
      source: TransactionSource.alipay,
      importFileId: 'import_alipay',
      amountCent: 1000,
      time: DateTime.utc(2026, 6, 1),
      merchant: '淘宝店铺',
      description: '淘宝订单',
      platform: 'taobao',
    );
    await _createTransaction(
      id: 'tx_b',
      amountCent: 1000,
      source: TransactionSource.bank,
      importFileId: 'import_bank',
      time: DateTime.utc(2026, 6, 1, 0, 5),
      merchant: '银行卡扣款',
      description: '淘宝店铺 淘宝订单扣款',
      platform: 'taobao',
    );

    await service.detectForTask('task_1');
    final second = await service.detectForTask('task_1');
    final groups = await duplicateDao.findOpenByTaskId('task_1');

    expect(second.createdGroups, 0);
    expect(groups, hasLength(1));
  });

  test('keepAll resolves group', () async {
    final groupId = await _createOneOpenGroup();

    await service.keepAll(groupId);
    final groups = await duplicateDao.findOpenByTaskId('task_1');

    expect(groups, isEmpty);
  });

  test('cancelMark resolves group and clears transaction duplicate flag',
      () async {
    final groupId = await _createOneOpenGroup();

    await service.cancelMark(groupId);
    final txA = await transactionDao.findById('tx_a');
    final txB = await transactionDao.findById('tx_b');

    expect(txA!.isDuplicateSuspected, isFalse);
    expect(txB!.isDuplicateSuspected, isFalse);
  });

  test('deleteSelected soft deletes selected transaction', () async {
    final groupId = await _createOneOpenGroup();

    await service.deleteSelected(groupId, transactionIds: ['tx_b']);
    final txA = await transactionDao.findById('tx_a');
    final txB = await transactionDao.findById('tx_b');

    expect(txA, isNotNull);
    expect(txB, isNull);
  });

  test('transaction rollback leaves no half-written duplicate group', () async {
    final failingService = DuplicateDetectionService(
      appDatabase: appDatabase,
      idGenerator: (_) => 'same_duplicate_id',
    );
    await _createTransaction(
      id: 'tx_a1',
      source: TransactionSource.alipay,
      importFileId: 'import_alipay',
      amountCent: 1000,
      time: DateTime.utc(2026, 6, 1),
      merchant: '淘宝店铺',
      description: '淘宝订单',
      platform: 'taobao',
      externalTransactionId: 'order_a',
    );
    await _createTransaction(
      id: 'tx_a2',
      source: TransactionSource.bank,
      importFileId: 'import_bank',
      amountCent: 1000,
      time: DateTime.utc(2026, 6, 1, 0, 5),
      merchant: '银行卡扣款',
      description: '淘宝店铺 淘宝订单扣款',
      platform: 'taobao',
      externalTransactionId: 'order_a',
    );
    await _createTransaction(
      id: 'tx_b1',
      source: TransactionSource.wechat,
      importFileId: 'import_wechat',
      amountCent: 2000,
      time: DateTime.utc(2026, 6, 2),
      merchant: '美团外卖',
      description: '晚餐订单',
      platform: 'meituan',
      externalTransactionId: 'order_b',
    );
    await _createTransaction(
      id: 'tx_b2',
      source: TransactionSource.bank,
      importFileId: 'import_bank',
      amountCent: 2000,
      time: DateTime.utc(2026, 6, 2, 0, 5),
      merchant: '银行卡扣款',
      description: '美团外卖 晚餐订单扣款',
      platform: 'meituan',
      externalTransactionId: 'order_b',
    );

    final result = await failingService.detectForTask('task_1');
    final db = await appDatabase.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM ${DatabaseConstants.duplicateGroupsTable}',
    );

    expect(result.success, isFalse);
    expect(rows.first['count'], 0);
  });
}

Future<void> _createImportFile(String id, TransactionSource source) async {
  await importFileDao.create(
    ImportFileModel(
      id: id,
      taskId: 'task_1',
      source: source,
      fileName: '$id.csv',
      status: ImportFileStatus.parsed,
      totalRows: 0,
      parsedRows: 0,
      failedRows: 0,
      createdAt: _now,
      updatedAt: _now,
    ),
  );
}

Future<void> _createTransaction({
  required String id,
  TransactionSource source = TransactionSource.manual,
  String? importFileId,
  TransactionDirection direction = TransactionDirection.expense,
  required int amountCent,
  required DateTime time,
  required String merchant,
  required String description,
  String? externalTransactionId,
  String platform = 'other',
}) async {
  await transactionDao.create(
    TransactionModel(
      id: id,
      taskId: 'task_1',
      importFileId: importFileId,
      categoryId: 'cat_other',
      source: source,
      paymentChannel: switch (source) {
        TransactionSource.wechat => PaymentChannel.wechat,
        TransactionSource.alipay => PaymentChannel.alipay,
        TransactionSource.bank => PaymentChannel.bankCard,
        TransactionSource.manual => PaymentChannel.other,
        TransactionSource.other => PaymentChannel.other,
      },
      direction: direction,
      amountCent: amountCent,
      currency: 'CNY',
      transactionTime: time,
      merchant: merchant,
      platform: platform,
      description: description,
      rawDescription: description,
      externalTransactionId: externalTransactionId,
      transactionFingerprint: id,
      categorySource: CategorySource.auto,
      isDuplicateSuspected: false,
      createdAt: _now,
      updatedAt: _now,
    ),
  );
}

Future<String> _createOneOpenGroup() async {
  await _createTransaction(
    id: 'tx_a',
    source: TransactionSource.alipay,
    importFileId: 'import_alipay',
    amountCent: 1000,
    time: DateTime.utc(2026, 6, 1),
    merchant: '淘宝店铺',
    description: '淘宝订单',
    platform: 'taobao',
  );
  await _createTransaction(
    id: 'tx_b',
    source: TransactionSource.bank,
    importFileId: 'import_bank',
    amountCent: 1000,
    time: DateTime.utc(2026, 6, 1, 0, 5),
    merchant: '银行卡扣款',
    description: '淘宝店铺 淘宝订单扣款',
    platform: 'taobao',
  );
  await service.detectForTask('task_1');
  final groups = await duplicateDao.findOpenByTaskId('task_1');
  return groups.single.group.id;
}

final _now = DateTime.utc(2026, 6, 28);
