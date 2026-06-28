import '../../data/enums/transaction_source.dart';

class TransactionFingerprint {
  const TransactionFingerprint._();

  static String generate({
    required TransactionSource source,
    required DateTime transactionTime,
    required int amountCent,
    String? merchant,
    String? rawDescription,
    String? externalTransactionId,
  }) {
    final externalId = _normalize(externalTransactionId);
    final parts = externalId.isNotEmpty
        ? [
            source.databaseValue,
            externalId,
            amountCent.toString(),
            transactionTime.toUtc().toIso8601String(),
          ]
        : [
            source.databaseValue,
            transactionTime.toUtc().toIso8601String(),
            amountCent.toString(),
            _normalize(merchant),
            _normalize(rawDescription),
          ];

    return _fnv1a32(parts.join('|'));
  }

  static String _normalize(String? value) {
    return (value ?? '').trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  static String _fnv1a32(String input) {
    var hash = 0x811c9dc5;
    for (final codeUnit in input.codeUnits) {
      hash ^= codeUnit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }

    return hash.toRadixString(16).padLeft(8, '0');
  }
}
