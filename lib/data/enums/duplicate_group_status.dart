enum DuplicateGroupStatus {
  open('open'),
  resolved('resolved'),
  ignored('ignored');

  const DuplicateGroupStatus(this.databaseValue);

  final String databaseValue;

  static DuplicateGroupStatus fromDatabaseValue(String? value) {
    return DuplicateGroupStatus.values.firstWhere(
      (status) => status.databaseValue == value,
      orElse: () => DuplicateGroupStatus.open,
    );
  }
}
