class TextSimilarity {
  const TextSimilarity._();

  static double compare(String? a, String? b) {
    final left = _normalize(a);
    final right = _normalize(b);

    if (left.isEmpty || right.isEmpty) {
      return 0;
    }
    if (left == right) {
      return 1;
    }
    if (left.contains(right) || right.contains(left)) {
      final shorter = left.length < right.length ? left.length : right.length;
      final longer = left.length > right.length ? left.length : right.length;
      return (0.75 + 0.25 * shorter / longer).clamp(0, 1);
    }

    final leftChars = left.runes.toSet();
    final rightChars = right.runes.toSet();
    final intersection = leftChars.intersection(rightChars).length;
    final union = leftChars.union(rightChars).length;

    if (union == 0) {
      return 0;
    }

    return intersection / union;
  }

  static double compareMultiple(List<String?> aParts, List<String?> bParts) {
    return compare(_joinParts(aParts), _joinParts(bParts));
  }

  static String _joinParts(List<String?> parts) {
    return parts
        .whereType<String>()
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' ');
  }

  static String _normalize(String? value) {
    final lower = (value ?? '').toLowerCase();
    final withoutNoiseWords = lower
        .replaceAll('有限公司', '')
        .replaceAll('有限责任公司', '')
        .replaceAll('支付', '')
        .replaceAll('付款', '')
        .replaceAll('收款', '')
        .replaceAll('订单', '')
        .replaceAll('商户', '')
        .replaceAll('商品', '')
        .replaceAll('备注', '')
        .replaceAll('扣款', '');

    return withoutNoiseWords
        .replaceAll(RegExp(r'[\s\p{P}\p{S}_]+', unicode: true), '')
        .trim();
  }
}
