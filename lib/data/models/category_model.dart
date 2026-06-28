import 'model_map_utils.dart';

class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.code,
    required this.name,
    this.icon,
    this.colorHex,
    required this.sortOrder,
    required this.isSystem,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String code;
  final String name;
  final String? icon;
  final String? colorHex;
  final int sortOrder;
  final bool isSystem;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory CategoryModel.fromMap(Map<String, Object?> map) {
    return CategoryModel(
      id: map['id'] as String,
      code: map['code'] as String,
      name: map['name'] as String,
      icon: map['icon'] as String?,
      colorHex: map['color_hex'] as String?,
      sortOrder: map['sort_order'] as int,
      isSystem: boolFromDb(map['is_system']),
      isActive: boolFromDb(map['is_active']),
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'icon': icon,
      'color_hex': colorHex,
      'sort_order': sortOrder,
      'is_system': boolToDb(isSystem),
      'is_active': boolToDb(isActive),
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  CategoryModel copyWith({
    String? id,
    String? code,
    String? name,
    Object? icon = unsetValue,
    Object? colorHex = unsetValue,
    int? sortOrder,
    bool? isSystem,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      icon: identical(icon, unsetValue) ? this.icon : icon as String?,
      colorHex: identical(colorHex, unsetValue)
          ? this.colorHex
          : colorHex as String?,
      sortOrder: sortOrder ?? this.sortOrder,
      isSystem: isSystem ?? this.isSystem,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
