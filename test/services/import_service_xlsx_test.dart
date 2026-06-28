import 'dart:io';

import 'package:excel/excel.dart' as xls;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/core/services/import_service.dart';
import 'package:wheres_my_money/data/dao/import_file_dao.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/dao/transaction_dao.dart';
import 'package:wheres_my_money/data/enums/import_file_status.dart';
import 'package:wheres_my_money/data/enums/transaction_source.dart';
import 'package:wheres_my_money/data/local/app_database.dart';
import 'package:wheres_my_money/data/models/task_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;
  late ImportService importService;
  late TaskDao taskDao;
  late ImportFileDao importFileDao;
  late TransactionDao transactionDao;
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
    importService = ImportService(
      appDatabase: appDatabase,
      idGenerator: nextId,
    );

    await taskDao.create(
      TaskModel(
        id: 'task_1',
        name: 'XLSX 导入测试',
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

  test('imports wechat xlsx bytes through ImportService', () async {
    final bytes = _buildXlsxBytes([
      ['交易时间', '交易对方', '商品', '收/支', '金额(元)', '交易单号'],
      ['2026-06-01 08:30:00', '奶茶店', '奶茶', '支出', '18.00', 'wx_xlsx_1'],
      ['2026-06-02 09:00:00', '朋友', '转账收款', '收入', '100.00', 'wx_xlsx_2'],
    ]);

    final preview = await importService.previewImportFileBytes(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat.xlsx',
      fileBytes: bytes,
    );

    expect(preview.success, isTrue);
    expect(preview.parsedRows, 2);

    final result = await importService.importBillFileBytes(
      taskId: 'task_1',
      source: TransactionSource.wechat,
      fileName: 'wechat.xlsx',
      fileBytes: bytes,
    );

    expect(result.success, isTrue);
    expect(result.status, ImportFileStatus.parsed);
    expect(result.insertedRows, 2);

    final importFile = await importFileDao.findById(result.importFileId);
    expect(importFile?.fileName, 'wechat.xlsx');
    expect(importFile?.fileSizeBytes, bytes.length);

    final transactions = await transactionDao.findByTaskId(
      'task_1',
      limit: 10,
    );
    expect(transactions, hasLength(2));
    expect(transactions.map((item) => item.amountCent), contains(1800));
  });
}

List<int> _buildXlsxBytes(List<List<String>> rows) {
  final workbook = xls.Excel.createExcel();
  final sheet = workbook['Sheet1'];

  for (final row in rows) {
    sheet.appendRow(
      row.map((value) => xls.TextCellValue(value)).toList(growable: false),
    );
  }

  final bytes = workbook.encode();
  if (bytes == null) {
    throw StateError('Failed to encode test workbook.');
  }
  return bytes;
}
