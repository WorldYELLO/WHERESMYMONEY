import 'dart:typed_data';

import 'package:excel/excel.dart';

String xlsxBytesToCsvContent(List<int> bytes) {
  final workbook = Excel.decodeBytes(Uint8List.fromList(bytes));

  for (final sheetName in workbook.tables.keys) {
    final sheet = workbook.tables[sheetName];
    if (sheet == null) {
      continue;
    }

    final rows = sheet.rows
        .map(_rowToStrings)
        .where((row) => row.any((cell) => cell.trim().isNotEmpty))
        .toList(growable: false);
    if (rows.isNotEmpty) {
      return rows.map(_toCsvRow).join('\n');
    }
  }

  throw const FormatException('XLSX 文件中没有可读取的表格数据。');
}

List<String> _rowToStrings(List<Data?> row) {
  return row.map((cell) {
    final value = cell?.value;
    if (value == null) {
      return '';
    }

    return value.toString().trim();
  }).toList(growable: false);
}

String _toCsvRow(List<String> row) {
  return row.map(_escapeCsvCell).join(',');
}

String _escapeCsvCell(String value) {
  if (!value.contains(',') && !value.contains('"') && !value.contains('\n')) {
    return value;
  }

  return '"${value.replaceAll('"', '""')}"';
}
