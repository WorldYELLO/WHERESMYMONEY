import '../enums/app_setting_value_type.dart';
import 'model_map_utils.dart';

class AppSettingModel {
  const AppSettingModel({
    required this.id,
    required this.key,
    this.value,
    required this.valueType,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String key;
  final String? value;
  final AppSettingValueType valueType;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory AppSettingModel.fromMap(Map<String, Object?> map) {
    return AppSettingModel(
      id: map['id'] as String,
      key: map['key'] as String,
      value: map['value'] as String?,
      valueType:
          AppSettingValueType.fromDatabaseValue(map['value_type'] as String?),
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'key': key,
      'value': value,
      'value_type': valueType.databaseValue,
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  AppSettingModel copyWith({
    String? id,
    String? key,
    Object? value = unsetValue,
    AppSettingValueType? valueType,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return AppSettingModel(
      id: id ?? this.id,
      key: key ?? this.key,
      value: identical(value, unsetValue) ? this.value : value as String?,
      valueType: valueType ?? this.valueType,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
