import '../enums/import_file_status.dart';
import '../enums/transaction_source.dart';
import 'model_map_utils.dart';

class ImportFileModel {
  const ImportFileModel({
    required this.id,
    required this.taskId,
    required this.source,
    required this.fileName,
    this.filePath,
    this.fileSizeBytes,
    this.fileHash,
    this.mimeType,
    this.parserName,
    required this.status,
    required this.totalRows,
    required this.parsedRows,
    required this.failedRows,
    this.errorMessage,
    this.parsedAt,
    this.confirmedAt,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;
  final String taskId;
  final TransactionSource source;
  final String fileName;
  final String? filePath;
  final int? fileSizeBytes;
  final String? fileHash;
  final String? mimeType;
  final String? parserName;
  final ImportFileStatus status;
  final int totalRows;
  final int parsedRows;
  final int failedRows;
  final String? errorMessage;
  final DateTime? parsedAt;
  final DateTime? confirmedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  factory ImportFileModel.fromMap(Map<String, Object?> map) {
    return ImportFileModel(
      id: map['id'] as String,
      taskId: map['task_id'] as String,
      source: TransactionSource.fromDatabaseValue(map['source'] as String?),
      fileName: map['file_name'] as String,
      filePath: map['file_path'] as String?,
      fileSizeBytes: map['file_size_bytes'] as int?,
      fileHash: map['file_hash'] as String?,
      mimeType: map['mime_type'] as String?,
      parserName: map['parser_name'] as String?,
      status: ImportFileStatus.fromDatabaseValue(map['status'] as String?),
      totalRows: map['total_rows'] as int,
      parsedRows: map['parsed_rows'] as int,
      failedRows: map['failed_rows'] as int,
      errorMessage: map['error_message'] as String?,
      parsedAt: nullableDateTimeFromDb(map['parsed_at']),
      confirmedAt: nullableDateTimeFromDb(map['confirmed_at']),
      createdAt: dateTimeFromDb(map['created_at']),
      updatedAt: dateTimeFromDb(map['updated_at']),
      deletedAt: nullableDateTimeFromDb(map['deleted_at']),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'task_id': taskId,
      'source': source.databaseValue,
      'file_name': fileName,
      'file_path': filePath,
      'file_size_bytes': fileSizeBytes,
      'file_hash': fileHash,
      'mime_type': mimeType,
      'parser_name': parserName,
      'status': status.databaseValue,
      'total_rows': totalRows,
      'parsed_rows': parsedRows,
      'failed_rows': failedRows,
      'error_message': errorMessage,
      'parsed_at': nullableDateTimeToDb(parsedAt),
      'confirmed_at': nullableDateTimeToDb(confirmedAt),
      'created_at': dateTimeToDb(createdAt),
      'updated_at': dateTimeToDb(updatedAt),
      'deleted_at': nullableDateTimeToDb(deletedAt),
    };
  }

  ImportFileModel copyWith({
    String? id,
    String? taskId,
    TransactionSource? source,
    String? fileName,
    Object? filePath = unsetValue,
    Object? fileSizeBytes = unsetValue,
    Object? fileHash = unsetValue,
    Object? mimeType = unsetValue,
    Object? parserName = unsetValue,
    ImportFileStatus? status,
    int? totalRows,
    int? parsedRows,
    int? failedRows,
    Object? errorMessage = unsetValue,
    Object? parsedAt = unsetValue,
    Object? confirmedAt = unsetValue,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = unsetValue,
  }) {
    return ImportFileModel(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      source: source ?? this.source,
      fileName: fileName ?? this.fileName,
      filePath:
          identical(filePath, unsetValue) ? this.filePath : filePath as String?,
      fileSizeBytes: identical(fileSizeBytes, unsetValue)
          ? this.fileSizeBytes
          : fileSizeBytes as int?,
      fileHash:
          identical(fileHash, unsetValue) ? this.fileHash : fileHash as String?,
      mimeType:
          identical(mimeType, unsetValue) ? this.mimeType : mimeType as String?,
      parserName: identical(parserName, unsetValue)
          ? this.parserName
          : parserName as String?,
      status: status ?? this.status,
      totalRows: totalRows ?? this.totalRows,
      parsedRows: parsedRows ?? this.parsedRows,
      failedRows: failedRows ?? this.failedRows,
      errorMessage: identical(errorMessage, unsetValue)
          ? this.errorMessage
          : errorMessage as String?,
      parsedAt: identical(parsedAt, unsetValue)
          ? this.parsedAt
          : parsedAt as DateTime?,
      confirmedAt: identical(confirmedAt, unsetValue)
          ? this.confirmedAt
          : confirmedAt as DateTime?,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: identical(deletedAt, unsetValue)
          ? this.deletedAt
          : deletedAt as DateTime?,
    );
  }
}
