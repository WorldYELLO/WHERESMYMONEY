import 'package:sqflite/sqflite.dart';

import '../enums/duplicate_group_status.dart';
import '../enums/duplicate_resolved_action.dart';
import '../enums/duplicate_user_decision.dart';
import '../local/app_database.dart';
import '../local/database_constants.dart';
import '../models/duplicate_group_item_model.dart';
import '../models/duplicate_group_model.dart';
import '../models/model_map_utils.dart';
import 'dao_utils.dart';

class DuplicateGroupWithItems {
  const DuplicateGroupWithItems({
    required this.group,
    required this.items,
  });

  final DuplicateGroupModel group;
  final List<DuplicateGroupItemModel> items;
}

class DuplicateDao {
  DuplicateDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<void> create(DuplicateGroupModel group) async {
    final db = await _db;
    await db.insert(DatabaseConstants.duplicateGroupsTable, group.toMap());
  }

  Future<void> update(DuplicateGroupModel group) async {
    final db = await _db;
    final updatedGroup = group.copyWith(updatedAt: DateTime.now().toUtc());
    await db.update(
      DatabaseConstants.duplicateGroupsTable,
      updatedGroup.toMap(),
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [group.id],
    );
  }

  Future<DuplicateGroupModel?> findById(String id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.duplicateGroupsTable,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return DuplicateGroupModel.fromMap(rows.first);
  }

  Future<void> addItem(DuplicateGroupItemModel item) async {
    final db = await _db;
    await db.insert(DatabaseConstants.duplicateGroupItemsTable, item.toMap());
  }

  Future<List<DuplicateGroupItemModel>> findItemsByGroupId(
    String duplicateGroupId,
  ) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.duplicateGroupItemsTable,
      where: 'duplicate_group_id = ? AND deleted_at IS NULL',
      whereArgs: [duplicateGroupId],
      orderBy: 'match_role DESC, similarity_score DESC',
    );

    return rows.map(DuplicateGroupItemModel.fromMap).toList(growable: false);
  }

  Future<List<DuplicateGroupWithItems>> findOpenByTaskId(String taskId) async {
    final db = await _db;
    final groupRows = await db.query(
      DatabaseConstants.duplicateGroupsTable,
      where: 'task_id = ? AND status = ? AND deleted_at IS NULL',
      whereArgs: [taskId, DuplicateGroupStatus.open.databaseValue],
      orderBy: 'created_at DESC',
    );

    final groups = groupRows.map(DuplicateGroupModel.fromMap);
    final result = <DuplicateGroupWithItems>[];

    for (final group in groups) {
      final items = await findItemsByGroupId(group.id);
      result.add(DuplicateGroupWithItems(group: group, items: items));
    }

    return result;
  }

  Future<void> updateUserResult({
    required String groupId,
    required DuplicateGroupStatus status,
    required DuplicateResolvedAction resolvedAction,
    Map<String, DuplicateUserDecision> itemDecisionsByItemId = const {},
    DateTime? resolvedAt,
  }) async {
    final db = await _db;
    final now = nowIsoUtc();
    final resolvedAtValue = dateTimeToDb(resolvedAt ?? DateTime.now().toUtc());

    await db.transaction((txn) async {
      await txn.update(
        DatabaseConstants.duplicateGroupsTable,
        {
          'status': status.databaseValue,
          'resolved_action': resolvedAction.databaseValue,
          'resolved_at': resolvedAtValue,
          'updated_at': now,
        },
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [groupId],
      );

      for (final entry in itemDecisionsByItemId.entries) {
        await txn.update(
          DatabaseConstants.duplicateGroupItemsTable,
          {
            'user_decision': entry.value.databaseValue,
            'updated_at': now,
          },
          where: 'id = ? AND duplicate_group_id = ? AND deleted_at IS NULL',
          whereArgs: [entry.key, groupId],
        );
      }
    });
  }

  Future<void> softDelete(String id) async {
    final db = await _db;
    final now = nowIsoUtc();

    await db.transaction((txn) async {
      await txn.update(
        DatabaseConstants.duplicateGroupsTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      await txn.update(
        DatabaseConstants.duplicateGroupItemsTable,
        {'deleted_at': now, 'updated_at': now},
        where: 'duplicate_group_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
    });
  }
}
