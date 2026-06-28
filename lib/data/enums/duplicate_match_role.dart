enum DuplicateMatchRole {
  primary('primary'),
  candidate('candidate');

  const DuplicateMatchRole(this.databaseValue);

  final String databaseValue;

  static DuplicateMatchRole fromDatabaseValue(String? value) {
    return DuplicateMatchRole.values.firstWhere(
      (role) => role.databaseValue == value,
      orElse: () => DuplicateMatchRole.candidate,
    );
  }
}
