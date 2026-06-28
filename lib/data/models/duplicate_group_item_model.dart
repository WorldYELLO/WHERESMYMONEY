import '../enums/duplicate_match_role.dart';
import '../enums/duplicate_user_decision.dart';
import 'model_map_utils.dart';

class DuplicateGroupItemModel {
  const DuplicateGroupItemModel({
    required this.id,
    required this.duplicateGroupId,
    required this.transactionId,
    required this.matchRole,
    required this.similarityScore,
    this.matchDetailsJson,
    required this.userDecision,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String duplicateGroupId;
  final String transactionId;
  final DuplicateMatchRole matchRole;
  final double similarityScore;
  final String? matchDetailsJson;
  final DuplicateUserDecision userDecision;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory DuplicateGroupItemModel.fromMap(Map<String, Object?> map) {
    return DuplicateGroupItemModel(
      id: map['id'] as String,
      duplicateGroupId: map['duplicate_group_id'] as String,
      transactionId: map['transaction_id'] as String,
      matchRole: DuplicateMatchRole.fromDatabaseValue(
        map['match_role'] as String?,
      ),
      similarityScore: (map['similarity_score'] as num).toDouble(),
      matchDetailsJson: map['match_details_json'] as String?,
      userDecision: DuplicateUserDecision.fromDatabaseValue(
        map['user_decision'] as String?,
      ),
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'duplicate_group_id': duplicateGroupId,
      'transaction_id': transactionId,
      'match_role': matchRole.databaseValue,
      'similarity_score': similarityScore,
      'match_details_json': matchDetailsJson,
      'user_decision': userDecision.databaseValue,
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  DuplicateGroupItemModel copyWith({
    String? id,
    String? duplicateGroupId,
    String? transactionId,
    DuplicateMatchRole? matchRole,
    double? similarityScore,
    Object? matchDetailsJson = unsetValue,
    DuplicateUserDecision? userDecision,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return DuplicateGroupItemModel(
      id: id ?? this.id,
      duplicateGroupId: duplicateGroupId ?? this.duplicateGroupId,
      transactionId: transactionId ?? this.transactionId,
      matchRole: matchRole ?? this.matchRole,
      similarityScore: similarityScore ?? this.similarityScore,
      matchDetailsJson: identical(matchDetailsJson, unsetValue)
          ? this.matchDetailsJson
          : matchDetailsJson as String?,
      userDecision: userDecision ?? this.userDecision,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
