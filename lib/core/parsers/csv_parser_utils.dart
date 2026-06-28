import 'dart:convert';

import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';

class CsvRecord {
  const CsvRecord({
    required this.rowNumber,
    required this.values,
  });

  final int rowNumber;
  final Map<String, String> values;

  String toJson() => jsonEncode(values);
}

class CsvTable {
  const CsvTable({
    required this.headers,
    required this.records,
  });

  final List<String> headers;
  final List<CsvRecord> records;
}

List<List<String>> parseCsvRows(String content) {
  final normalized = content
      .replaceFirst('\uFEFF', '')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  final rows = <List<String>>[];
  var currentCell = StringBuffer();
  var currentRow = <String>[];
  var inQuotes = false;

  for (var i = 0; i < normalized.length; i++) {
    final char = normalized[i];

    if (char == '"') {
      final nextIsQuote = i + 1 < normalized.length && normalized[i + 1] == '"';
      if (inQuotes && nextIsQuote) {
        currentCell.write('"');
        i++;
      } else {
        inQuotes = !inQuotes;
      }
      continue;
    }

    if (char == ',' && !inQuotes) {
      currentRow.add(_cleanCell(currentCell.toString()));
      currentCell = StringBuffer();
      continue;
    }

    if (char == '\n' && !inQuotes) {
      currentRow.add(_cleanCell(currentCell.toString()));
      currentCell = StringBuffer();
      if (currentRow.any((cell) => cell.trim().isNotEmpty)) {
        rows.add(currentRow);
      }
      currentRow = <String>[];
      continue;
    }

    currentCell.write(char);
  }

  currentRow.add(_cleanCell(currentCell.toString()));
  if (currentRow.any((cell) => cell.trim().isNotEmpty)) {
    rows.add(currentRow);
  }

  return rows;
}

CsvTable? parseCsvTableByHeaderAliases(
  String content, {
  required List<List<String>> headerAliasGroups,
}) {
  final rows = parseCsvRows(content);
  final headerIndex = findHeaderIndex(rows, headerAliasGroups);
  if (headerIndex == -1) {
    return null;
  }

  final headers = rows[headerIndex].map(_cleanCell).toList(growable: false);
  final records = <CsvRecord>[];

  for (var index = headerIndex + 1; index < rows.length; index++) {
    final row = rows[index];
    if (row.every((cell) => cell.trim().isEmpty)) {
      continue;
    }

    final values = <String, String>{};
    for (var column = 0; column < headers.length; column++) {
      final header = headers[column];
      if (header.isEmpty) {
        continue;
      }
      values[header] = column < row.length ? row[column].trim() : '';
    }
    records.add(CsvRecord(rowNumber: index + 1, values: values));
  }

  return CsvTable(headers: headers, records: records);
}

int findHeaderIndex(
  List<List<String>> rows,
  List<List<String>> headerAliasGroups,
) {
  for (var i = 0; i < rows.length; i++) {
    final normalizedHeaders = rows[i].map(normalizeHeader).toSet();
    final matched = headerAliasGroups.every(
      (aliases) => aliases.any(
        (alias) => normalizedHeaders.contains(normalizeHeader(alias)),
      ),
    );
    if (matched) {
      return i;
    }
  }

  return -1;
}

String? valueFor(Map<String, String> row, List<String> aliases) {
  final normalizedAliases = aliases.map(normalizeHeader).toSet();
  for (final entry in row.entries) {
    if (normalizedAliases.contains(normalizeHeader(entry.key))) {
      final value = entry.value.trim();
      return value.isEmpty ? null : value;
    }
  }

  return null;
}

String normalizeHeader(String value) {
  return value
      .replaceFirst('\uFEFF', '')
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll('（', '(')
      .replaceAll('）', ')')
      .trim()
      .toLowerCase();
}

int parseAmountCent(String value) {
  final cleaned = value
      .replaceAll('¥', '')
      .replaceAll('￥', '')
      .replaceAll(',', '')
      .replaceAll('元', '')
      .replaceAll(' ', '')
      .trim();
  final match = RegExp(r'[+-]?\d+(?:\.\d+)?').firstMatch(cleaned);
  if (match == null) {
    throw FormatException('Invalid amount: $value');
  }

  final amount = match.group(0)!;
  final unsigned =
      amount.startsWith('-') || amount.startsWith('+') ? amount.substring(1) : amount;
  final parts = unsigned.split('.');
  final yuan = int.parse(parts[0]);
  final centText = parts.length > 1 ? parts[1] : '';
  final cents = int.parse(centText.padRight(2, '0').substring(0, 2));
  return yuan * 100 + cents;
}

DateTime parseFlexibleDateTime(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw const FormatException('Empty datetime');
  }

  final normalized = trimmed
      .replaceAll('年', '-')
      .replaceAll('月', '-')
      .replaceAll('日', '')
      .replaceAll('/', '-')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final match = RegExp(
    r'^(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?',
  ).firstMatch(normalized);
  if (match != null) {
    return DateTime.utc(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4) ?? '0'),
      int.parse(match.group(5) ?? '0'),
      int.parse(match.group(6) ?? '0'),
    );
  }

  return DateTime.parse(trimmed).toUtc();
}

TransactionDirection parseDirectionFromText(
  String? text, {
  String? typeText,
  bool preferTransferKeywords = false,
}) {
  final directionText = (text ?? '').trim().toLowerCase();
  final type = (typeText ?? '').trim().toLowerCase();
  final combined = '$directionText $type';
  final hasTransferKeyword = combined.contains('转账') ||
      combined.contains('红包') ||
      combined.contains('提现') ||
      combined.contains('充值') ||
      combined.contains('transfer');

  if (preferTransferKeywords && hasTransferKeyword) {
    return TransactionDirection.transfer;
  }

  if (directionText.contains('支出') ||
      directionText == 'expense' ||
      directionText == 'out' ||
      directionText == 'debit') {
    return TransactionDirection.expense;
  }
  if (directionText.contains('收入') ||
      directionText == 'income' ||
      directionText == 'in' ||
      directionText == 'credit') {
    return TransactionDirection.income;
  }
  if (hasTransferKeyword || directionText.contains('转账')) {
    return TransactionDirection.transfer;
  }

  return TransactionDirection.transfer;
}

PaymentChannel parsePaymentChannel(String? value) {
  final text = (value ?? '').trim().toLowerCase();
  if (text.contains('微信') || text == 'wechat') {
    return PaymentChannel.wechat;
  }
  if (text.contains('支付宝') || text == 'alipay') {
    return PaymentChannel.alipay;
  }
  if (text.contains('银行') ||
      text.contains('银行卡') ||
      text.contains('信用卡') ||
      text.contains('储蓄卡') ||
      text.contains('card') ||
      text.contains('bank')) {
    return PaymentChannel.bankCard;
  }
  if (text.contains('现金') || text == 'cash') {
    return PaymentChannel.cash;
  }

  return PaymentChannel.other;
}

String detectPlatform(String? merchant, String? description) {
  final text = '${merchant ?? ''} ${description ?? ''}'.toLowerCase();
  if (text.contains('淘宝') || text.contains('taobao')) {
    return 'taobao';
  }
  if (text.contains('京东') || text.contains('jd.com') || text.contains('jd')) {
    return 'jd';
  }
  if (text.contains('美团') || text.contains('meituan')) {
    return 'meituan';
  }
  if (text.contains('拼多多') || text.contains('pinduoduo')) {
    return 'pinduoduo';
  }
  if (text.contains('饿了么') || text.contains('eleme')) {
    return 'eleme';
  }
  if (text.contains('滴滴') || text.contains('didi')) {
    return 'didi';
  }
  if (text.contains('线下') ||
      text.contains('超市') ||
      text.contains('便利店') ||
      text.contains('商场')) {
    return 'offline';
  }

  return 'other';
}

String joinDescription(List<String?> parts) {
  return parts
      .whereType<String>()
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .join(' ');
}

String _cleanCell(String value) {
  return value.replaceFirst('\uFEFF', '').trim();
}
