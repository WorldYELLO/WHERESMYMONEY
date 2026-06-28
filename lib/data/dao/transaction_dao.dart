import 'package:sqflite/sqflite.dart';

import '../enums/category_source.dart';
import '../enums/payment_channel.dart';
import '../enums/transaction_direction.dart';
import '../enums/transaction_source.dart';
import '../local/app_database.dart';
import '../local/database_constants.dart';
import '../models/model_map_utils.dart';
import '../models/transaction_model.dart';
import 'dao_utils.dart';

class TransactionDao {
  TransactionDao(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Database> get _db => _appDatabase.database;

  Future<void> create(TransactionModel transaction) async {
    final db = await _db;
    await db.insert(DatabaseConstants.transactionsTable, transaction.toMap());
  }

  Future<void> createAll(List<TransactionModel> transactions) async {
    if (transactions.isEmpty) {
      return;
    }

    final db = await _db;
    final batch = db.batch();
    for (final transaction in transactions) {
      batch.insert(DatabaseConstants.transactionsTable, transaction.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<void> update(TransactionModel transaction) async {
    final db = await _db;
    final updatedTransaction =
        transaction.copyWith(updatedAt: DateTime.now().toUtc());
    await db.update(
      DatabaseConstants.transactionsTable,
      updatedTransaction.toMap(),
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [transaction.id],
    );
  }

  Future<TransactionModel?> findById(String id) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseConstants.transactionsTable,
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return TransactionModel.fromMap(rows.first);
  }

  Future<List<TransactionModel>> findByTaskId(
    String taskId, {
    DateTime? startTime,
    DateTime? endTime,
    String? categoryId,
    TransactionSource? source,
    PaymentChannel? paymentChannel,
    TransactionDirection? direction,
    String? platform,
    int limit = 50,
    int offset = 0,
  }) async {
    final db = await _db;
    final whereParts = <String>[
      'task_id = ?',
      'deleted_at IS NULL',
    ];
    final args = <Object?>[taskId];

    if (startTime != null) {
      whereParts.add('transaction_time >= ?');
      args.add(dateTimeToDb(startTime));
    }
    if (endTime != null) {
      whereParts.add('transaction_time <= ?');
      args.add(dateTimeToDb(endTime));
    }
    if (categoryId != null) {
      whereParts.add('category_id = ?');
      args.add(categoryId);
    }
    if (source != null) {
      whereParts.add('source = ?');
      args.add(source.databaseValue);
    }
    if (paymentChannel != null) {
      whereParts.add('payment_channel = ?');
      args.add(paymentChannel.databaseValue);
    }
    if (direction != null) {
      whereParts.add('direction = ?');
      args.add(direction.databaseValue);
    }
    if (platform != null) {
      whereParts.add('platform = ?');
      args.add(platform);
    }

    final rows = await db.query(
      DatabaseConstants.transactionsTable,
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'transaction_time DESC, created_at DESC',
      limit: limit,
      offset: offset,
    );

    return rows.map(TransactionModel.fromMap).toList(growable: false);
  }

  Future<void> updateCategory(
    String transactionId,
    String categoryId,
  ) async {
    final db = await _db;
    await db.update(
      DatabaseConstants.transactionsTable,
      {
        'category_id': categoryId,
        'category_source': CategorySource.manual.databaseValue,
        'updated_at': nowIsoUtc(),
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [transactionId],
    );
  }

  Future<void> markDuplicateSuspected(
    String transactionId, {
    required bool isSuspected,
  }) async {
    final db = await _db;
    await db.update(
      DatabaseConstants.transactionsTable,
      {
        'is_duplicate_suspected': boolToDb(isSuspected),
        'updated_at': nowIsoUtc(),
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [transactionId],
    );
  }

  Future<void> softDelete(String id) async {
    final db = await _db;
    final now = nowIsoUtc();

    await db.update(
      DatabaseConstants.transactionsTable,
      {'deleted_at': now, 'updated_at': now},
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
  }
}
