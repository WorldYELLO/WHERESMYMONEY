enum DuplicateUserDecision {
  pending('pending'),
  keep('keep'),
  delete('delete'),
  notDuplicate('not_duplicate');

  const DuplicateUserDecision(this.databaseValue);

  final String databaseValue;

  static DuplicateUserDecision fromDatabaseValue(String? value) {
    return DuplicateUserDecision.values.firstWhere(
      (decision) => decision.databaseValue == value,
      orElse: () => DuplicateUserDecision.pending,
    );
  }
}
