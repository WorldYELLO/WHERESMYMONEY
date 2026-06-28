import 'package:sqflite/sqflite.dart';

import '../enums/import_file_status.dart';
import '../local/app_database.dart';
import '../local/database_constants.dart';
import '../models/import_file_model.dart';
import '../models/model_map_utils.dart';
import 'dao_utils.dart';

class ImportFileDao {
  ImportFileDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<void> create(ImportFileModel file) async {
    final db = await _db;
    await db.insert(DatabaseConstants.importFilesTable, file.toMap());
  }

  Future<void> update(ImportFileModel file) async {
    final db = await _db;
    final updatedFile = file.copyWith(updatedAt: DateTime.now().toUtc());
    await db.update(
      DatabaseConstants.importFilesTable,
      updatedFile.toMap(),
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [file.id],
    );
  }

  Future<ImportFileModel?> findById(String id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.importFilesTable,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return ImportFileModel.fromMap(rows.first);
  }

  Future<List<ImportFileModel>> findByTaskId(String taskId) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.importFilesTable,
      where: 'task_id = ? AND deleted_at IS NULL',
      whereArgs: [taskId],
      orderBy: 'created_at DESC',
    );

    return rows.map(ImportFileModel.fromMap).toList(growable: false);
  }

  Future<void> updateParsingStatus(
    String id, {
    required ImportFileStatus status,
    int? totalRows,
    int? parsedRows,
    int? failedRows,
    String? errorMessage,
    DateTime? parsedAt,
    DateTime? confirmedAt,
  }) async {
    final db = await _db;
    final values = <String, Object?>{
      'status': status.databaseValue,
      'updated_at': nowIsoUtc(),
    };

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
      values['parsed_at'] = dateTimeToDb(parsedAt);
    }
    if (confirmedAt != null) {
      values['confirmed_at'] = dateTimeToDb(confirmedAt);
    }

    await db.update(
      DatabaseConstants.importFilesTable,
      values,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }

  Future<void> softDelete(String id) async {
    final db = await _db;
    final now = nowIsoUtc();

    await db.transaction((txn) async {
      await txn.update(
        DatabaseConstants.importFilesTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        DatabaseConstants.transactionsTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'import_file_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
    });
  }
}
