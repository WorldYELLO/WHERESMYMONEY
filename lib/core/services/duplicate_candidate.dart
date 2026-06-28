class DuplicateCandidate {
  const DuplicateCandidate({
    required this.transactionAId,
    required this.transactionBId,
    required this.amountCent,
    required this.confidence,
    required this.matchRule,
    required this.reason,
    required this.textSimilarity,
    required this.timeDifference,
  });

  final String transactionAId;
  final String transactionBId;
  final int amountCent;
  final double confidence;
  final String matchRule;
  final String reason;
  final double textSimilarity;
  final Duration timeDifference;
}
