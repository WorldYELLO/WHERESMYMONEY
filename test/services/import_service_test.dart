import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/core/parsers/bill_parser.dart';
import 'package:wheres_my_money/core/parsers/bill_parser_factory.dart';
import 'package:wheres_my_money/core/parsers/parse_result.dart';
import 'package:wheres_my_money/core/parsers/parsed_transaction.dart';
import 'package:wheres_my_money/core/services/import_service.dart';
import 'package:wheres_my_money/data/dao/import_file_dao.dart';
import 'package:wheres_my_money/data/dao/statistics_dao.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/dao/transaction_dao.dart';
import 'package:wheres_my_money/data/enums/import_file_status.dart';
import 'package:wheres_my_money/data/enums/payment_channel.dart';
import 'package:wheres_my_money/data/enums/transaction_direction.dart';
import 'package:wheres_my_money/data/enums/transaction_source.dart';
import 'package:wheres_my_money/data/local/app_database.dart';
import 'package:wheres_my_money/data/local/database_constants.dart';
import 'package:wheres_my_money/data/models/task_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late TaskDao taskDao;
  late ImportFileDao importFileDao;
  late TransactionDao transactionDao;
  late StatisticsDao statisticsDao;
  late ImportService importService;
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
    importFileDao = ImportFileDao(appDatabase);
    transactionDao = TransactionDao(appDatabase);
    statisticsDao = StatisticsDao(appDatabase);
    importService = ImportService(
      appDatabase: appDatabase,
      idGenerator: nextId,
    );

    await taskDao.create(
      TaskModel(
        id: 'task_1',
        name: '2026 年 6 月消费复盘',
        startDate: DateTime(2026, 6),
        endDate: DateTime(2026, 6, 30),
        createdAt: DateTime.utc(2026, 6, 28),
        updatedAt: DateTime.utc(2026, 6, 28),
      ),
    );
  });

  tearDown(() async {
    await appDatabase.close();
  });

  test('imports wechat csv and writes import file plus transactions', () async {
    final result = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat.csv',
      fileContent: _wechatCsvAllValid,
    );

    final importFile = await importFileDao.findById(result.importFileId);
    final transactions = await transactionDao.findByTaskId('task_1');
    final summary = await statisticsDao.getCashFlowSummary('task_1');

    expect(result.success, isTrue);
    expect(result.status, ImportFileStatus.parsed);
    expect(result.insertedRows, 3);
    expect(importFile, isNotNull);
    expect(importFile!.status, ImportFileStatus.parsed);
    expect(importFile.parsedRows, 3);
    expect(transactions, hasLength(3));
    expect(summary.totalExpenseCent, 5150);
    expect(summary.totalIncomeCent, 20000);
  });

  test('preview parses first rows without writing transactions', () async {
    final preview = await importService.previewImport(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat.csv',
      fileContent: _wechatCsvAllValid,
    );

    final transactions = await transactionDao.findByTaskId('task_1');

    expect(preview.success, isTrue);
    expect(preview.previewTransactions, hasLength(3));
    expect(preview.totalRows, 3);
    expect(transactions, isEmpty);
  });

  test('marks partial_success when some rows fail', () async {
    final result = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat_partial.csv',
      fileContent: _wechatCsvPartial,
    );

    final importFile = await importFileDao.findById(result.importFileId);
    final transactions = await transactionDao.findByTaskId('task_1');

    expect(result.success, isTrue);
    expect(result.status, ImportFileStatus.partialSuccess);
    expect(result.parsedRows, 2);
    expect(result.failedRows, 1);
    expect(result.errors, hasLength(1));
    expect(importFile!.status, ImportFileStatus.partialSuccess);
    expect(transactions, hasLength(2));
  });

  test('marks failed when all rows fail', () async {
    final result = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat_failed.csv',
      fileContent: _wechatCsvAllInvalid,
    );

    final importFile = await importFileDao.findById(result.importFileId);
    final transactions = await transactionDao.findByTaskId('task_1');

    expect(result.success, isFalse);
    expect(result.status, ImportFileStatus.failed);
    expect(result.insertedRows, 0);
    expect(result.failedRows, 2);
    expect(importFile!.status, ImportFileStatus.failed);
    expect(transactions, isEmpty);
  });

  test('writes automatic category result to transaction category id', () async {
    final result = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat.csv',
      fileContent: _wechatCsvAllValid,
    );

    final transactions = await transactionDao.findByTaskId('task_1');
    final foodTransaction = transactions.firstWhere(
      (transaction) => transaction.merchant == '美团外卖',
    );

    expect(result.success, isTrue);
    expect(foodTransaction.categoryId, 'cat_food');
    expect(foodTransaction.categoryRule, 'keyword.food');
  });

  test('same file import returns duplicate warning', () async {
    final first = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat.csv',
      fileContent: _wechatCsvAllValid,
    );
    final second = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat_again.csv',
      fileContent: _wechatCsvAllValid,
    );

    expect(first.success, isTrue);
    expect(second.success, isTrue);
    expect(second.warnings, isNotEmpty);
    expect(second.warnings.first, contains('可能已经导入过'));
  });

  test('skips duplicate rows within the same file', () async {
    final result = await importService.importBill(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat_duplicate_rows.csv',
      fileContent: _wechatCsvDuplicateRows,
    );

    final transactions = await transactionDao.findByTaskId('task_1');

    expect(result.success, isTrue);
    expect(result.parsedRows, 2);
    expect(result.insertedRows, 1);
    expect(result.skippedDuplicateRows, 1);
    expect(result.warnings, isNotEmpty);
    expect(transactions, hasLength(1));
  });

  test('rolls back when transaction insert fails', () async {
    final failingService = ImportService(
      appDatabase: appDatabase,
      idGenerator: nextId,
      parserFactory: BillParserFactory(
        parsers: [_InvalidCategoryParser()],
      ),
    );

    final result = await failingService.importBill(
      taskId: 'task_1',
      source: TransactionSource.bank,
      fileName: 'bad.csv',
      fileContent: 'valid fake content',
    );

    final db = await appDatabase.database;
    final importFileCountRows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM ${DatabaseConstants.importFilesTable}',
    );
    final transactionCountRows = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM ${DatabaseConstants.transactionsTable}',
    );

    expect(result.success, isFalse);
    expect(result.status, ImportFileStatus.failed);
    expect(result.errorMessage, contains('回滚'));
    expect(importFileCountRows.first['count'], 0);
    expect(transactionCountRows.first['count'], 0);
  });
}

const _wechatHeader = '''
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
''';

const _wechatCsvAllValid = '''
$_wechatHeader
2026-06-01 12:00:00,商户消费,美团外卖,午餐套餐,支出,35.50,零钱,支付成功,wx001,,午饭
2026-06-02 18:30:00,商户消费,滴滴出行,打车,支出,16.00,零钱,支付成功,wx002,,交通
2026-06-03 09:00:00,转账收款,朋友A,转账,收入,200.00,零钱,支付成功,wx003,,还款
''';

const _wechatCsvPartial = '''
$_wechatHeader
2026-06-01 12:00:00,商户消费,美团外卖,午餐套餐,支出,35.50,零钱,支付成功,wx001,,午饭
2026-06-02 18:30:00,商户消费,滴滴出行,打车,支出,16.00,零钱,支付成功,wx002,,交通
2026-06-03 09:00:00,商户消费,坏数据,错误金额,支出,abc,零钱,支付成功,wx003,,
''';

const _wechatCsvAllInvalid = '''
$_wechatHeader
2026-06-01 12:00:00,商户消费,坏数据,错误金额,支出,abc,零钱,支付成功,wx001,,
2026-06-02 12:00:00,商户消费,坏数据,错误金额,支出,def,零钱,支付成功,wx002,,
''';

const _wechatCsvDuplicateRows = '''
$_wechatHeader
2026-06-01 12:00:00,商户消费,美团外卖,午餐套餐,支出,35.50,零钱,支付成功,wx001,,午饭
2026-06-01 12:00:00,商户消费,美团外卖,午餐套餐,支出,35.50,零钱,支付成功,wx001,,午饭
''';

class _InvalidCategoryParser implements BillParser {
  @override
  String get parserName => 'invalid_category_parser';

  @override
  TransactionSource get supportedSource => TransactionSource.bank;

  @override
  bool canParse(String content) => true;

  @override
  ParseResult parse(
    String content, {
    required String taskId,
    required String? importFileId,
  }) {
    return ParseResult(
      success: true,
      totalRows: 1,
      parsedRows: 1,
      failedRows: 0,
      transactions: [
        ParsedTransaction(
          taskId: taskId,
          importFileId: importFileId,
          source: TransactionSource.bank,
          paymentChannel: PaymentChannel.bankCard,
          direction: TransactionDirection.expense,
          amountCent: 100,
          currency: 'CNY',
          transactionTime: DateTime.utc(2026, 6, 1),
          merchant: 'bad merchant',
          platform: 'other',
          description: 'invalid category',
          rawDescription: 'invalid category',
          externalTransactionId: 'bad_tx_1',
          transactionFingerprint: 'bad_fingerprint_1',
          rawDataJson: '{"bad":true}',
          categoryId: 'cat_missing',
          categoryRule: 'test.invalid_category',
        ),
      ],
      errors: const [],
    );
  }
}
