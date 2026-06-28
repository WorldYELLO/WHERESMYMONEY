import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../data/enums/import_file_status.dart';
import '../../data/enums/transaction_source.dart';
import '../../data/local/app_database.dart';
import '../../data/local/database_constants.dart';
import '../../data/models/import_file_model.dart';
import '../../data/models/transaction_model.dart';
import '../parsers/bill_parser.dart';
import '../parsers/bill_parser_factory.dart';
import '../parsers/parse_result.dart';
import '../parsers/xlsx_table_converter.dart';
import '../utils/bill_file_decoder.dart';
import 'import_preview.dart';
import 'import_result.dart';

typedef IdGenerator = String Function(String prefix);

class ImportService {
  ImportService({
    required AppDatabase appDatabase,
    BillParserFactory? parserFactory,
    IdGenerator? idGenerator,
  })  : _appDatabase = appDatabase,
        _parserFactory = parserFactory ?? BillParserFactory(),
        _idGenerator = idGenerator ?? _defaultIdGenerator;

  final AppDatabase _appDatabase;
  final BillParserFactory _parserFactory;
  final IdGenerator _idGenerator;

  Future<ImportPreview> previewImport({
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required String fileContent,
  }) async {
    return _previewContent(
      taskId: taskId,
      source: source,
      fileContent: fileContent,
    );
  }

  Future<ImportPreview> previewImportFileBytes({
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required List<int> fileBytes,
    String? mimeType,
  }) async {
    try {
      final fileContent = _decodeImportFileContent(
        fileName: fileName,
        fileBytes: fileBytes,
        mimeType: mimeType,
      );
      return _previewContent(
        taskId: taskId,
        source: source,
        fileContent: fileContent,
      );
    } catch (error) {
      return ImportPreview(
        success: false,
        totalRows: 0,
        parsedRows: 0,
        failedRows: 0,
        previewTransactions: const [],
        errors: const [],
        errorMessage: _friendlyDecodeError(error),
      );
    }
  }

  Future<ImportPreview> _previewContent({
    required String taskId,
    required TransactionSource source,
    required String fileContent,
  }) async {
    final parser = _selectParser(source, fileContent);
    if (parser == null) {
      return const ImportPreview(
        success: false,
        totalRows: 0,
        parsedRows: 0,
        failedRows: 0,
        previewTransactions: [],
        errors: [],
        errorMessage: '没有找到可用的账单解析器，请检查来源和 CSV/XLSX 表头。',
      );
    }

    final parseResult = parser.parse(
      fileContent,
      taskId: taskId,
      importFileId: null,
    );

    return ImportPreview(
      success: parseResult.success,
      totalRows: parseResult.totalRows,
      parsedRows: parseResult.parsedRows,
      failedRows: parseResult.failedRows,
      previewTransactions:
          parseResult.transactions.take(10).toList(growable: false),
      errors: _formatParseErrors(parseResult),
      errorMessage: parseResult.errorMessage,
    );
  }

  Future<ImportResult> importBill({
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required String fileContent,
    String? filePath,
    String? mimeType,
  }) async {
    final fileBytes = utf8.encode(fileContent);
    return _importContent(
      taskId: taskId,
      source: source,
      fileName: fileName,
      fileContent: fileContent,
      fileSizeBytes: fileBytes.length,
      fileHash: _hashBytes(fileBytes),
      filePath: filePath,
      mimeType: mimeType,
    );
  }

  Future<ImportResult> importBillFileBytes({
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required List<int> fileBytes,
    String? filePath,
    String? mimeType,
  }) async {
    try {
      final fileContent = _decodeImportFileContent(
        fileName: fileName,
        fileBytes: fileBytes,
        mimeType: mimeType,
      );
      return _importContent(
        taskId: taskId,
        source: source,
        fileName: fileName,
        fileContent: fileContent,
        fileSizeBytes: fileBytes.length,
        fileHash: _hashBytes(fileBytes),
        filePath: filePath,
        mimeType: mimeType,
      );
    } catch (error) {
      return _recordDecodeFailure(
        taskId: taskId,
        source: source,
        fileName: fileName,
        fileSizeBytes: fileBytes.length,
        fileHash: _hashBytes(fileBytes),
        filePath: filePath,
        mimeType: mimeType,
        errorMessage: _friendlyDecodeError(error),
      );
    }
  }

  Future<ImportResult> _importContent({
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required String fileContent,
    required int fileSizeBytes,
    required String fileHash,
    String? filePath,
    String? mimeType,
  }) async {
    final importFileId = _idGenerator('import_file');
    final warnings = <String>[];
    final db = await _appDatabase.database;

    try {
      return await db.transaction((txn) async {
        final now = DateTime.now().toUtc();
        final duplicateFileCount = Sqflite.firstIntValue(
              await txn.rawQuery(
                '''
                SELECT COUNT(*)
                FROM ${DatabaseConstants.importFilesTable}
                WHERE task_id = ?
                  AND source = ?
                  AND file_hash = ?
                  AND deleted_at IS NULL
                ''',
                [taskId, source.databaseValue, fileHash],
              ),
            ) ??
            0;

        if (duplicateFileCount > 0) {
          warnings.add('检测到同一任务下可能已经导入过相同内容的文件。');
        }

        final pendingFile = ImportFileModel(
          id: importFileId,
          taskId: taskId,
          source: source,
          fileName: fileName,
          filePath: filePath,
          fileSizeBytes: fileSizeBytes,
          fileHash: duplicateFileCount > 0 ? null : fileHash,
          mimeType: mimeType,
          status: ImportFileStatus.pending,
          totalRows: 0,
          parsedRows: 0,
          failedRows: 0,
          createdAt: now,
          updatedAt: now,
        );

        await txn.insert(
          DatabaseConstants.importFilesTable,
          pendingFile.toMap(),
        );
        await _updateImportStatus(
          txn,
          importFileId: importFileId,
          status: ImportFileStatus.parsing,
          parserName: null,
        );

        final parser = _selectParser(source, fileContent);
        if (parser == null) {
          const message = '没有找到可用的账单解析器，请检查来源和 CSV/XLSX 表头。';
          await _updateImportStatus(
            txn,
            importFileId: importFileId,
            status: ImportFileStatus.failed,
            totalRows: 0,
            parsedRows: 0,
            failedRows: 0,
            errorMessage: message,
          );

          return ImportResult(
            success: false,
            importFileId: importFileId,
            status: ImportFileStatus.failed,
            totalRows: 0,
            parsedRows: 0,
            failedRows: 0,
            insertedRows: 0,
            skippedDuplicateRows: 0,
            warnings: List.unmodifiable(warnings),
            errors: const [],
            errorMessage: message,
          );
        }

        final parseResult = parser.parse(
          fileContent,
          taskId: taskId,
          importFileId: importFileId,
        );
        final modelBuild = _buildTransactionModels(parseResult);
        final batch = txn.batch();

        for (final transaction in modelBuild.transactions) {
          batch.insert(
            DatabaseConstants.transactionsTable,
            transaction.toMap(),
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }

        if (modelBuild.transactions.isNotEmpty) {
          await batch.commit(noResult: true);
        }

        final finalStatus = _statusFor(parseResult);
        final errorMessage = parseResult.errorMessage;
        await _updateImportStatus(
          txn,
          importFileId: importFileId,
          status: finalStatus,
          parserName: parser.parserName,
          totalRows: parseResult.totalRows,
          parsedRows: parseResult.parsedRows,
          failedRows: parseResult.failedRows,
          errorMessage: errorMessage,
          parsedAt: DateTime.now().toUtc(),
        );

        final parseErrors = _formatParseErrors(parseResult);
        if (modelBuild.skippedDuplicateRows > 0) {
          warnings.add(
            '文件中存在重复交易行，已跳过 ${modelBuild.skippedDuplicateRows} 条。',
          );
        }

        return ImportResult(
          success: finalStatus != ImportFileStatus.failed,
          importFileId: importFileId,
          status: finalStatus,
          totalRows: parseResult.totalRows,
          parsedRows: parseResult.parsedRows,
          failedRows: parseResult.failedRows,
          insertedRows: modelBuild.transactions.length,
          skippedDuplicateRows: modelBuild.skippedDuplicateRows,
          warnings: List.unmodifiable(warnings),
          errors: parseErrors,
          errorMessage: errorMessage,
        );
      });
    } catch (error) {
      return ImportResult(
        success: false,
        importFileId: importFileId,
        status: ImportFileStatus.failed,
        totalRows: 0,
        parsedRows: 0,
        failedRows: 0,
        insertedRows: 0,
        skippedDuplicateRows: 0,
        warnings: List.unmodifiable(warnings),
        errors: [error.toString()],
        errorMessage: '导入事务失败，已回滚本次写入。',
      );
    }
  }

  Future<ImportResult> _recordDecodeFailure({
    required String taskId,
    required TransactionSource source,
    required String fileName,
    required int fileSizeBytes,
    required String fileHash,
    String? filePath,
    String? mimeType,
    required String errorMessage,
  }) async {
    final importFileId = _idGenerator('import_file');
    final now = DateTime.now().toUtc();
    final db = await _appDatabase.database;

    try {
      await db.insert(
        DatabaseConstants.importFilesTable,
        ImportFileModel(
          id: importFileId,
          taskId: taskId,
          source: source,
          fileName: fileName,
          filePath: filePath,
          fileSizeBytes: fileSizeBytes,
          fileHash: fileHash,
          mimeType: mimeType,
          status: ImportFileStatus.failed,
          totalRows: 0,
          parsedRows: 0,
          failedRows: 0,
          errorMessage: errorMessage,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
      );
    } catch (_) {
      // If even the failed import record cannot be written, still return a
      // user-readable failure result to keep the import flow recoverable.
    }

    return ImportResult(
      success: false,
      importFileId: importFileId,
      status: ImportFileStatus.failed,
      totalRows: 0,
      parsedRows: 0,
      failedRows: 0,
      insertedRows: 0,
      skippedDuplicateRows: 0,
      warnings: const [],
      errors: [errorMessage],
      errorMessage: errorMessage,
    );
  }

  BillParser? _selectParser(TransactionSource source, String content) {
    final parserBySource = _parserFactory.bySource(source);
    if (parserBySource != null && parserBySource.canParse(content)) {
      return parserBySource;
    }

    return _parserFactory.detect(content);
  }

  _BuiltTransactions _buildTransactionModels(ParseResult parseResult) {
    final seenFingerprints = <String>{};
    final transactions = <TransactionModel>[];
    var skippedDuplicateRows = 0;

    for (final parsedTransaction in parseResult.transactions) {
      final fingerprint = parsedTransaction.transactionFingerprint;
      if (fingerprint.isNotEmpty && !seenFingerprints.add(fingerprint)) {
        skippedDuplicateRows++;
        continue;
      }

      transactions.add(
        parsedTransaction.toTransactionModel(
          id: _idGenerator('transaction'),
        ),
      );
    }

    return _BuiltTransactions(
      transactions: transactions,
      skippedDuplicateRows: skippedDuplicateRows,
    );
  }

  ImportFileStatus _statusFor(ParseResult parseResult) {
    if (!parseResult.success || parseResult.parsedRows == 0) {
      return ImportFileStatus.failed;
    }
    if (parseResult.failedRows > 0) {
      return ImportFileStatus.partialSuccess;
    }
    return ImportFileStatus.parsed;
  }

  List<String> _formatParseErrors(ParseResult parseResult) {
    return parseResult.errors
        .map((error) => '第 ${error.rowNumber} 行：${error.message}')
        .toList(growable: false);
  }

  Future<void> _updateImportStatus(
    Transaction txn, {
    required String importFileId,
    required ImportFileStatus status,
    String? parserName,
    int? totalRows,
    int? parsedRows,
    int? failedRows,
    String? errorMessage,
    DateTime? parsedAt,
  }) async {
    final values = <String, Object?>{
      'status': status.databaseValue,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };

    if (parserName != null) {
      values['parser_name'] = parserName;
    }
    if (totalRows != null) {
      values['total_rows'] = totalRows;
    }
    if (parsedRows != null) {
      values['parsed_rows'] = parsedRows;
    }
    if (failedRows != null) {
      values['failed_rows'] = failedRows;
    }
    if (errorMessage != null) {
      values['error_message'] = errorMessage;
    }
    if (parsedAt != null) {
      values['parsed_at'] = parsedAt.toUtc().toIso8601String();
    }

    await txn.update(
      DatabaseConstants.importFilesTable,
      values,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [importFileId],
    );
  }

  static String _defaultIdGenerator(String prefix) {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final salt = _hashContent('$prefix|$now|${Object().hashCode}');
    return '${prefix}_${now}_$salt';
  }

  static String _hashContent(String content) {
    return _hashBytes(content.codeUnits);
  }

  static String _hashBytes(Iterable<int> bytes) {
    var hash = 0x811c9dc5;
    for (final byte in bytes) {
      hash ^= byte & 0xff;
      hash = (hash * 0x01000193) & 0xffffffff;
    }

    return hash.toRadixString(16).padLeft(8, '0');
  }

  static String _decodeImportFileContent({
    required String fileName,
    required List<int> fileBytes,
    String? mimeType,
  }) {
    if (_isXlsxFile(fileName, mimeType)) {
      return xlsxBytesToCsvContent(fileBytes);
    }
    if (_isUnsupportedLegacyExcel(fileName, mimeType)) {
      throw const FormatException('暂不支持 .xls，请另存为 .xlsx 后再导入。');
    }

    return BillFileDecoder.decodeCsvBytes(fileBytes);
  }

  static bool _isXlsxFile(String fileName, String? mimeType) {
    final lowerName = fileName.toLowerCase();
    final lowerMime = (mimeType ?? '').toLowerCase();
    return lowerName.endsWith('.xlsx') ||
        lowerMime.contains(
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );
  }

  static bool _isUnsupportedLegacyExcel(String fileName, String? mimeType) {
    final lowerName = fileName.toLowerCase();
    final lowerMime = (mimeType ?? '').toLowerCase();
    return lowerName.endsWith('.xls') ||
        lowerMime.contains('application/vnd.ms-excel');
  }

  static String _friendlyDecodeError(Object error) {
    final message = error.toString();
    if (message.contains('xls')) {
      return '暂不支持 .xls，请另存为 .xlsx 后再导入。';
    }
    if (message.contains('XLSX') || message.contains('Excel')) {
      return 'XLSX 文件读取失败，请确认文件未损坏，且第一张工作表包含账单表头。';
    }
    return '文件读取失败，请确认选择的是 CSV 或 XLSX 文件。';
  }
}

class _BuiltTransactions {
  const _BuiltTransactions({
    required this.transactions,
    required this.skippedDuplicateRows,
  });

  final List<TransactionModel> transactions;
  final int skippedDuplicateRows;
}
