import 'package:sqflite/sqflite.dart';

import '../local/app_database.dart';
import '../local/database_constants.dart';
import '../models/category_model.dart';
import 'dao_utils.dart';

class CategoryDao {
  CategoryDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<void> create(CategoryModel category) async {
    final db = await _db;
    await db.insert(DatabaseConstants.categoriesTable, category.toMap());
  }

  Future<void> update(CategoryModel category) async {
    final db = await _db;
    final updatedCategory =
        category.copyWith(updatedAt: DateTime.now().toUtc());
    await db.update(
      DatabaseConstants.categoriesTable,
      updatedCategory.toMap(),
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [category.id],
    );
  }

  Future<CategoryModel?> findById(String id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.categoriesTable,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return CategoryModel.fromMap(rows.first);
  }

  Future<List<CategoryModel>> findAllActive() async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.categoriesTable,
      where: 'is_active = 1 AND deleted_at IS NULL',
      orderBy: 'sort_order ASC',
    );

    return rows.map(CategoryModel.fromMap).toList(growable: false);
  }

  Future<CategoryModel?> findByCode(String code) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.categoriesTable,
      where: 'code = ? AND deleted_at IS NULL',
      whereArgs: [code],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return CategoryModel.fromMap(rows.first);
  }

  Future<CategoryModel?> findDefaultOther() {
    return findById(DatabaseConstants.defaultCategoryId);
  }

  Future<void> softDelete(String id) async {
    final db = await _db;
    final now = nowIsoUtc();
    await db.update(
      DatabaseConstants.categoriesTable,
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }
}
