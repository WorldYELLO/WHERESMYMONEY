import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../data/enums/duplicate_group_status.dart';
import '../../data/enums/duplicate_match_role.dart';
import '../../data/enums/duplicate_resolved_action.dart';
import '../../data/enums/duplicate_user_decision.dart';
import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';
import '../../data/enums/transaction_source.dart';
import '../../data/local/app_database.dart';
import '../../data/local/database_constants.dart';
import '../../data/models/model_map_utils.dart';
import '../../data/models/transaction_model.dart';
import '../utils/text_similarity.dart';
import 'duplicate_candidate.dart';
import 'duplicate_detection_result.dart';

typedef DuplicateIdGenerator = String Function(String prefix);

class DuplicateDetectionService {
  DuplicateDetectionService({
    required AppDatabase appDatabase,
    DuplicateIdGenerator? idGenerator,
  })  : _appDatabase = appDatabase,
        _idGenerator = idGenerator ?? _defaultIdGenerator;

  final AppDatabase _appDatabase;
  final DuplicateIdGenerator _idGenerator;

  Future<DuplicateDetectionResult> detectForTask(String taskId) async {
    final db = await _appDatabase.database;
    var scannedTransactions = 0;

    try {
      return await db.transaction((txn) async {
        await _softDeleteLegacyOpenGroups(txn, taskId);
        final transactions = await _loadDetectableTransactions(txn, taskId);
        scannedTransactions = transactions.length;
        final candidates = _findCandidates(transactions);
        var createdGroups = 0;
        var createdItems = 0;
        final markedTransactionIds = <String>{};

        for (final candidate in candidates) {
          final alreadyExists = await _duplicatePairExists(
            txn,
            candidate.transactionAId,
            candidate.transactionBId,
          );
          if (alreadyExists) {
            continue;
          }

          final transactionA = transactions.firstWhere(
            (transaction) => transaction.id == candidate.transactionAId,
          );
          final groupId = _idGenerator('duplicate_group');
          final now = DateTime.now().toUtc().toIso8601String();
          await txn.insert(DatabaseConstants.duplicateGroupsTable, {
            'id': groupId,
            'task_id': taskId,
            'status': DuplicateGroupStatus.open.databaseValue,
            'reason': candidate.reason,
            'match_rule': candidate.matchRule,
            'confidence': candidate.confidence,
            'amount_cent': candidate.amountCent,
            'representative_transaction_time':
                dateTimeToDb(transactionA.transactionTime),
            'resolved_action': DuplicateResolvedAction.none.databaseValue,
            'created_at': now,
            'updated_at': now,
          });
          createdGroups++;

          await _insertDuplicateItem(
            txn,
            groupId: groupId,
            transactionId: candidate.transactionAId,
            role: DuplicateMatchRole.primary,
            similarityScore: candidate.textSimilarity,
            candidate: candidate,
            now: now,
          );
          await _insertDuplicateItem(
            txn,
            groupId: groupId,
            transactionId: candidate.transactionBId,
            role: DuplicateMatchRole.candidate,
            similarityScore: candidate.textSimilarity,
            candidate: candidate,
            now: now,
          );
          createdItems += 2;
          markedTransactionIds
            ..add(candidate.transactionAId)
            ..add(candidate.transactionBId);
        }

        for (final transactionId in markedTransactionIds) {
          await txn.update(
            DatabaseConstants.transactionsTable,
            {
              'is_duplicate_suspected': 1,
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            },
            where: 'id = ? AND deleted_at IS NULL',
            whereArgs: [transactionId],
          );
        }

        return DuplicateDetectionResult(
          success: true,
          taskId: taskId,
          scannedTransactions: scannedTransactions,
          createdGroups: createdGroups,
          createdItems: createdItems,
          markedTransactions: markedTransactionIds.length,
          warnings: const [],
          errors: const [],
        );
      });
    } catch (error) {
      return DuplicateDetectionResult(
        success: false,
        taskId: taskId,
        scannedTransactions: scannedTransactions,
        createdGroups: 0,
        createdItems: 0,
        markedTransactions: 0,
        warnings: const [],
        errors: [error.toString()],
        errorMessage: '疑似重复检测失败，已回滚本次写入。',
      );
    }
  }

  Future<void> keepAll(String groupId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final now = DateTime.now().toUtc().toIso8601String();
      await _updateGroupResolution(
        txn,
        groupId: groupId,
        action: DuplicateResolvedAction.keepAll,
        now: now,
      );
      await txn.update(
        DatabaseConstants.duplicateGroupItemsTable,
        {
          'user_decision': DuplicateUserDecision.keep.databaseValue,
          'updated_at': now,
        },
        where: 'duplicate_group_id = ? AND deleted_at IS NULL',
        whereArgs: [groupId],
      );
    });
  }

  Future<void> cancelMark(String groupId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final now = DateTime.now().toUtc().toIso8601String();
      final transactionIds = await _transactionIdsForGroup(txn, groupId);
      await _updateGroupResolution(
        txn,
        groupId: groupId,
        action: DuplicateResolvedAction.cancelMark,
        now: now,
      );
      await txn.update(
        DatabaseConstants.duplicateGroupItemsTable,
        {
          'user_decision': DuplicateUserDecision.notDuplicate.databaseValue,
          'updated_at': now,
        },
        where: 'duplicate_group_id = ? AND deleted_at IS NULL',
        whereArgs: [groupId],
      );

      for (final transactionId in transactionIds) {
        final openCount =
            await _openGroupCountForTransaction(txn, transactionId);
        if (openCount == 0) {
          await txn.update(
            DatabaseConstants.transactionsTable,
            {'is_duplicate_suspected': 0, 'updated_at': now},
            where: 'id = ? AND deleted_at IS NULL',
            whereArgs: [transactionId],
          );
        }
      }
    });
  }

  Future<void> deleteSelected(
    String groupId, {
    required List<String> transactionIds,
  }) async {
    final selectedIds = transactionIds.toSet();
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final now = DateTime.now().toUtc().toIso8601String();
      final groupTransactionIds = await _transactionIdsForGroup(txn, groupId);
      await _updateGroupResolution(
        txn,
        groupId: groupId,
        action: DuplicateResolvedAction.deleteSelected,
        now: now,
      );

      for (final transactionId in groupTransactionIds) {
        final shouldDelete = selectedIds.contains(transactionId);
        await txn.update(
          DatabaseConstants.duplicateGroupItemsTable,
          {
            'user_decision': shouldDelete
                ? DuplicateUserDecision.delete.databaseValue
                : DuplicateUserDecision.keep.databaseValue,
            'updated_at': now,
          },
          where:
              'duplicate_group_id = ? AND transaction_id = ? AND deleted_at IS NULL',
          whereArgs: [groupId, transactionId],
        );

        if (shouldDelete) {
          await txn.update(
            DatabaseConstants.transactionsTable,
            {'deleted_at': now, 'updated_at': now},
            where: 'id = ? AND deleted_at IS NULL',
            whereArgs: [transactionId],
          );
        }
      }
    });
  }

  List<DuplicateCandidate> _findCandidates(
      List<TransactionModel> transactions) {
    final candidates = <DuplicateCandidate>[];
    final seenPairs = <String>{};

    for (var i = 0; i < transactions.length; i++) {
      for (var j = i + 1; j < transactions.length; j++) {
        final candidate = _candidateFor(transactions[i], transactions[j]);
        if (candidate == null) {
          continue;
        }

        final key =
            _pairKey(candidate.transactionAId, candidate.transactionBId);
        if (seenPairs.add(key)) {
          candidates.add(candidate);
        }
      }
    }

    return candidates;
  }

  DuplicateCandidate? _candidateFor(TransactionModel a, TransactionModel b) {
    if (a.direction != TransactionDirection.expense ||
        b.direction != TransactionDirection.expense) {
      return null;
    }
    if (a.amountCent == 0 || b.amountCent == 0) {
      return null;
    }
    if (a.importFileId != null &&
        a.importFileId == b.importFileId &&
        a.transactionFingerprint != null &&
        a.transactionFingerprint == b.transactionFingerprint) {
      return null;
    }

    final timeDiff = _timeDifference(a.transactionTime, b.transactionTime);
    if (timeDiff > const Duration(minutes: 10)) {
      return null;
    }
    if (!_isCrossPlatformOrderPaymentPair(a, b)) {
      return null;
    }
    final amountDifference = (a.amountCent - b.amountCent).abs();
    if (amountDifference > _amountToleranceCent(a, b)) {
      return null;
    }

    final similarity = TextSimilarity.compareMultiple(
      [a.merchant, a.description, a.rawDescription],
      [b.merchant, b.description, b.rawDescription],
    );
    if (similarity < 0.35) {
      return null;
    }

    final confidence = amountDifference == 0
        ? (similarity >= 0.7 ? 0.85 : 0.75)
        : (similarity >= 0.7 ? 0.78 : 0.68);

    return _candidate(
      a,
      b,
      confidence: confidence,
      matchRule: _commercePaymentMatchRule,
      reason: amountDifference == 0
          ? '购物平台订单与支付渠道扣款在 10 分钟内金额相同且资金流向方相似'
          : '购物平台订单与支付渠道扣款在 10 分钟内金额相近且资金流向方相似',
      textSimilarity: similarity,
      timeDifference: timeDiff,
    );
  }

  DuplicateCandidate _candidate(
    TransactionModel a,
    TransactionModel b, {
    required double confidence,
    required String matchRule,
    required String reason,
    required double textSimilarity,
    required Duration timeDifference,
  }) {
    return DuplicateCandidate(
      transactionAId: a.id,
      transactionBId: b.id,
      amountCent: a.amountCent,
      confidence: confidence,
      matchRule: matchRule,
      reason: reason,
      textSimilarity: textSimilarity,
      timeDifference: timeDifference,
    );
  }

  Future<List<TransactionModel>> _loadDetectableTransactions(
    Transaction txn,
    String taskId,
  ) async {
    final range = await _taskDateRange(txn, taskId);
    final rangeWhere = _transactionWhere(range);
    final rows = await txn.query(
      DatabaseConstants.transactionsTable,
      where: '''
        task_id = ?
        AND direction = ?
        AND amount_cent > 0
        AND deleted_at IS NULL
        ${rangeWhere.sql}
      ''',
      whereArgs: [
        taskId,
        TransactionDirection.expense.databaseValue,
        ...rangeWhere.args,
      ],
      orderBy: 'amount_cent ASC, transaction_time ASC',
    );

    return rows.map(TransactionModel.fromMap).toList(growable: false);
  }

  Future<bool> _duplicatePairExists(
    Transaction txn,
    String transactionAId,
    String transactionBId,
  ) async {
    final rows = await txn.rawQuery(
      '''
      SELECT dgi.duplicate_group_id
      FROM ${DatabaseConstants.duplicateGroupItemsTable} dgi
      JOIN ${DatabaseConstants.duplicateGroupsTable} dg
        ON dg.id = dgi.duplicate_group_id
      WHERE dgi.deleted_at IS NULL
        AND dg.deleted_at IS NULL
        AND dgi.transaction_id IN (?, ?)
      GROUP BY dgi.duplicate_group_id
      HAVING COUNT(DISTINCT dgi.transaction_id) = 2
      LIMIT 1
      ''',
      [transactionAId, transactionBId],
    );

    return rows.isNotEmpty;
  }

  Future<void> _softDeleteLegacyOpenGroups(
    Transaction txn,
    String taskId,
  ) async {
    final rows = await txn.query(
      DatabaseConstants.duplicateGroupsTable,
      columns: ['id'],
      where: '''
        task_id = ?
        AND status = ?
        AND (match_rule IS NULL OR match_rule != ?)
        AND deleted_at IS NULL
      ''',
      whereArgs: [
        taskId,
        DuplicateGroupStatus.open.databaseValue,
        _commercePaymentMatchRule,
      ],
    );
    if (rows.isEmpty) {
      return;
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final groupIds = rows.map((row) => row['id'] as String).toList();
    final placeholders = List.filled(groupIds.length, '?').join(', ');

    await txn.update(
      DatabaseConstants.duplicateGroupsTable,
      {
        'deleted_at': now,
        'updated_at': now,
      },
      where: 'id IN ($placeholders) AND deleted_at IS NULL',
      whereArgs: groupIds,
    );
    await txn.update(
      DatabaseConstants.duplicateGroupItemsTable,
      {
        'deleted_at': now,
        'updated_at': now,
      },
      where: 'duplicate_group_id IN ($placeholders) AND deleted_at IS NULL',
      whereArgs: groupIds,
    );
    await txn.rawUpdate(
      '''
      UPDATE ${DatabaseConstants.transactionsTable}
      SET is_duplicate_suspected = 0,
          updated_at = ?
      WHERE task_id = ?
        AND deleted_at IS NULL
        AND id NOT IN (
          SELECT dgi.transaction_id
          FROM ${DatabaseConstants.duplicateGroupItemsTable} dgi
          JOIN ${DatabaseConstants.duplicateGroupsTable} dg
            ON dg.id = dgi.duplicate_group_id
          WHERE dgi.deleted_at IS NULL
            AND dg.deleted_at IS NULL
            AND dg.status = ?
        )
      ''',
      [now, taskId, DuplicateGroupStatus.open.databaseValue],
    );
  }

  Future<void> _insertDuplicateItem(
    Transaction txn, {
    required String groupId,
    required String transactionId,
    required DuplicateMatchRole role,
    required double similarityScore,
    required DuplicateCandidate candidate,
    required String now,
  }) async {
    await txn.insert(DatabaseConstants.duplicateGroupItemsTable, {
      'id': _idGenerator('duplicate_group_item'),
      'duplicate_group_id': groupId,
      'transaction_id': transactionId,
      'match_role': role.databaseValue,
      'similarity_score': similarityScore,
      'match_details_json': jsonEncode({
        'amount_cent': candidate.amountCent,
        'match_rule': candidate.matchRule,
        'reason': candidate.reason,
        'text_similarity': candidate.textSimilarity,
        'time_difference_minutes': candidate.timeDifference.inMinutes,
      }),
      'user_decision': DuplicateUserDecision.pending.databaseValue,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> _updateGroupResolution(
    Transaction txn, {
    required String groupId,
    required DuplicateResolvedAction action,
    required String now,
  }) async {
    await txn.update(
      DatabaseConstants.duplicateGroupsTable,
      {
        'status': DuplicateGroupStatus.resolved.databaseValue,
        'resolved_action': action.databaseValue,
        'resolved_at': now,
        'updated_at': now,
      },
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [groupId],
    );
  }

  Future<List<String>> _transactionIdsForGroup(
    Transaction txn,
    String groupId,
  ) async {
    final rows = await txn.query(
      DatabaseConstants.duplicateGroupItemsTable,
      columns: ['transaction_id'],
      where: 'duplicate_group_id = ? AND deleted_at IS NULL',
      whereArgs: [groupId],
    );

    return rows
        .map((row) => row['transaction_id'] as String)
        .toList(growable: false);
  }

  Future<int> _openGroupCountForTransaction(
    Transaction txn,
    String transactionId,
  ) async {
    final rows = await txn.rawQuery(
      '''
      SELECT COUNT(*) AS count
      FROM ${DatabaseConstants.duplicateGroupItemsTable} dgi
      JOIN ${DatabaseConstants.duplicateGroupsTable} dg
        ON dg.id = dgi.duplicate_group_id
      WHERE dgi.transaction_id = ?
        AND dgi.deleted_at IS NULL
        AND dg.deleted_at IS NULL
        AND dg.status = ?
      ''',
      [transactionId, DuplicateGroupStatus.open.databaseValue],
    );

    return rows.first['count'] as int;
  }

  bool _isCrossPlatformOrderPaymentPair(
      TransactionModel a, TransactionModel b) {
    final isCrossSource =
        a.source != b.source || a.paymentChannel != b.paymentChannel;
    if (!isCrossSource) {
      return false;
    }

    final hasCommerceSignal =
        _hasCommercePlatformSignal(a) || _hasCommercePlatformSignal(b);
    final hasPaymentSignal =
        _hasPaymentChannelSignal(a) || _hasPaymentChannelSignal(b);
    return hasCommerceSignal && hasPaymentSignal;
  }

  bool _hasCommercePlatformSignal(TransactionModel transaction) {
    final platform = _normalizedPlatform(transaction.platform);
    if (_commercePlatforms.contains(platform)) {
      return true;
    }

    final text = _combinedText(transaction);
    return _commerceKeywords.any(text.contains);
  }

  bool _hasPaymentChannelSignal(TransactionModel transaction) {
    return transaction.source == TransactionSource.wechat ||
        transaction.source == TransactionSource.alipay ||
        transaction.source == TransactionSource.bank ||
        transaction.paymentChannel == PaymentChannel.wechat ||
        transaction.paymentChannel == PaymentChannel.alipay ||
        transaction.paymentChannel == PaymentChannel.bankCard;
  }

  int _amountToleranceCent(TransactionModel a, TransactionModel b) {
    final maxAmount = a.amountCent > b.amountCent ? a.amountCent : b.amountCent;
    final percentTolerance = (maxAmount * 0.01).round();
    return percentTolerance > 100 ? percentTolerance : 100;
  }

  String _combinedText(TransactionModel transaction) {
    return [
      transaction.platform,
      transaction.merchant,
      transaction.description,
      transaction.rawDescription,
    ]
        .whereType<String>()
        .map((part) => part.trim().toLowerCase())
        .where((part) => part.isNotEmpty)
        .join(' ');
  }

  String _normalizedPlatform(String? platform) {
    final value = (platform ?? '').trim().toLowerCase();
    return value.isEmpty ? 'other' : value;
  }

  Duration _timeDifference(DateTime a, DateTime b) {
    return a.toUtc().difference(b.toUtc()).abs();
  }

  String _pairKey(String a, String b) {
    return (a.compareTo(b) <= 0) ? '$a|$b' : '$b|$a';
  }

  Future<_TaskDateRange?> _taskDateRange(Transaction txn, String taskId) async {
    final rows = await txn.query(
      DatabaseConstants.tasksTable,
      columns: ['start_date', 'end_date'],
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [taskId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }

    final startDate = dateOnlyFromDb(rows.first['start_date']);
    final endDate = dateOnlyFromDb(rows.first['end_date']);
    return _TaskDateRange(
      startInclusive: DateTime.utc(
        startDate.year,
        startDate.month,
        startDate.day,
      ),
      endExclusive: DateTime.utc(
        endDate.year,
        endDate.month,
        endDate.day,
      ).add(const Duration(days: 1)),
    );
  }

  _SqlClause _transactionWhere(_TaskDateRange? range) {
    if (range == null) {
      return const _SqlClause(sql: '', args: []);
    }

    return _SqlClause(
      sql: 'AND transaction_time >= ? AND transaction_time < ?',
      args: [
        dateTimeToDb(range.startInclusive),
        dateTimeToDb(range.endExclusive),
      ],
    );
  }

  static String _defaultIdGenerator(String prefix) {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    final salt = Object().hashCode.toRadixString(16);
    return '${prefix}_${now}_$salt';
  }

  static const Set<String> _commercePlatforms = {
    'taobao',
    'tmall',
    'jd',
    'pinduoduo',
    'meituan',
    'eleme',
    'dianping',
  };

  static const String _commercePaymentMatchRule =
      'commerce_platform_payment.amount_time_counterparty';

  static const List<String> _commerceKeywords = [
    '淘宝',
    '天猫',
    '京东',
    '拼多多',
    '美团',
    '饿了么',
    '大众点评',
    'taobao',
    'tmall',
    'jd',
    'pinduoduo',
    'meituan',
    'eleme',
  ];
}

class _TaskDateRange {
  const _TaskDateRange({
    required this.startInclusive,
    required this.endExclusive,
  });

  final DateTime startInclusive;
  final DateTime endExclusive;
}

class _SqlClause {
  const _SqlClause({
    required this.sql,
    required this.args,
  });

  final String sql;
  final List<Object?> args;
}
