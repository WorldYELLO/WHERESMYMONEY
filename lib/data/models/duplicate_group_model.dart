import '../enums/duplicate_group_status.dart';
import '../enums/duplicate_resolved_action.dart';
import 'model_map_utils.dart';

class DuplicateGroupModel {
  const DuplicateGroupModel({
    required this.id,
    required this.taskId,
    required this.status,
    this.reason,
    this.matchRule,
    required this.confidence,
    this.amountCent,
    this.representativeTransactionTime,
    required this.resolvedAction,
    this.resolvedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String taskId;
  final DuplicateGroupStatus status;
  final String? reason;
  final String? matchRule;
  final double confidence;
  final int? amountCent;
  final DateTime? representativeTransactionTime;
  final DuplicateResolvedAction resolvedAction;
  final DateTime? resolvedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory DuplicateGroupModel.fromMap(Map<String, Object?> map) {
    return DuplicateGroupModel(
      id: map['id'] as String,
      taskId: map['task_id'] as String,
      status: DuplicateGroupStatus.fromDatabaseValue(map['status'] as String?),
      reason: map['reason'] as String?,
      matchRule: map['match_rule'] as String?,
      confidence: (map['confidence'] as num).toDouble(),
      amountCent: map['amount_cent'] as int?,
      representativeTransactionTime:
          nullableDateTimeFromDb(map['representative_transaction_time']),
      resolvedAction: DuplicateResolvedAction.fromDatabaseValue(
        map['resolved_action'] as String?,
      ),
      resolvedAt: nullableDateTimeFromDb(map['resolved_at']),
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'task_id': taskId,
      'status': status.databaseValue,
      'reason': reason,
      'match_rule': matchRule,
      'confidence': confidence,
      'amount_cent': amountCent,
      'representative_transaction_time':
          nullableDateTimeToDb(representativeTransactionTime),
      'resolved_action': resolvedAction.databaseValue,
      'resolved_at': nullableDateTimeToDb(resolvedAt),
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  DuplicateGroupModel copyWith({
    String? id,
    String? taskId,
    DuplicateGroupStatus? status,
    Object? reason = unsetValue,
    Object? matchRule = unsetValue,
    double? confidence,
    Object? amountCent = unsetValue,
    Object? representativeTransactionTime = unsetValue,
    DuplicateResolvedAction? resolvedAction,
    Object? resolvedAt = unsetValue,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return DuplicateGroupModel(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      status: status ?? this.status,
      reason: identical(reason, unsetValue) ? this.reason : reason as String?,
      matchRule: identical(matchRule, unsetValue)
          ? this.matchRule
          : matchRule as String?,
      confidence: confidence ?? this.confidence,
      amountCent: identical(amountCent, unsetValue)
          ? this.amountCent
          : amountCent as int?,
      representativeTransactionTime:
          identical(representativeTransactionTime, unsetValue)
              ? this.representativeTransactionTime
              : representativeTransactionTime as DateTime?,
      resolvedAction: resolvedAction ?? this.resolvedAction,
      resolvedAt: identical(resolvedAt, unsetValue)
          ? this.resolvedAt
          : resolvedAt as DateTime?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
