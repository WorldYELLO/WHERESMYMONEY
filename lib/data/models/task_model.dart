import 'model_map_utils.dart';

class TaskModel {
  const TaskModel({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    this.note,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final String? note;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory TaskModel.fromMap(Map<String, Object?> map) {
    return TaskModel(
      id: map['id'] as String,
      name: map['name'] as String,
      startDate: dateOnlyFromDb(map['start_date']),
      endDate: dateOnlyFromDb(map['end_date']),
      note: map['note'] as String?,
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'start_date': dateOnlyToDb(startDate),
      'end_date': dateOnlyToDb(endDate),
      'note': note,
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  TaskModel copyWith({
    String? id,
    String? name,
    DateTime? startDate,
    DateTime? endDate,
    Object? note = unsetValue,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return TaskModel(
      id: id ?? this.id,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      note: identical(note, unsetValue) ? this.note : note as String?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
