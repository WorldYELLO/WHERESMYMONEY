enum ImportFileStatus {
  pending('pending'),
  parsing('parsing'),
  parsed('parsed'),
  failed('failed'),
  partialSuccess('partial_success'),
  confirmed('confirmed');

  const ImportFileStatus(this.databaseValue);

  final String databaseValue;

  static ImportFileStatus fromDatabaseValue(String? value) {
    return ImportFileStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => ImportFileStatus.pending,
    );
  }
}
