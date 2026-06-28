import 'package:sqflite/sqflite.dart';

import '../local/app_database.dart';
import '../local/database_constants.dart';
import '../models/task_model.dart';
import 'dao_utils.dart';

class TaskDao {
  TaskDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<void> create(TaskModel task) async {
    final db = await _db;
    await db.insert(DatabaseConstants.tasksTable, task.toMap());
  }

  Future<void> update(TaskModel task) async {
    final db = await _db;
    final updatedTask = task.copyWith(updatedAt: DateTime.now().toUtc());
    await db.update(
      DatabaseConstants.tasksTable,
      updatedTask.toMap(),
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [task.id],
    );
  }

  Future<TaskModel?> findById(String id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tasksTable,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return TaskModel.fromMap(rows.first);
  }

  Future<TaskModel?> findDetail(String id) {
    return findById(id);
  }

  Future<List<TaskModel>> findAllActive() async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.tasksTable,
      where: 'deleted_at IS NULL',
      orderBy: 'created_at DESC',
    );

    return rows.map(TaskModel.fromMap).toList(growable: false);
  }

  Future<void> softDelete(String id) async {
    final db = await _db;
    final now = nowIsoUtc();

    await db.transaction((txn) async {
      await txn.update(
        DatabaseConstants.tasksTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        DatabaseConstants.importFilesTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'task_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        DatabaseConstants.transactionsTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'task_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        DatabaseConstants.duplicateGroupsTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'task_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.rawUpdate(
        '''
        UPDATE ${DatabaseConstants.duplicateGroupItemsTable}
        SET deleted_at = ?, updated_at = ?
        WHERE deleted_at IS NULL
          AND duplicate_group_id IN (
            SELECT id FROM ${DatabaseConstants.duplicateGroupsTable}
            WHERE task_id = ?
          )
        ''',
        [now, now, id],
      );
    });
  }
}
