enum CategorySource {
  auto('auto'),
  manual('manual'),
  imported('imported'),
  unknown('unknown');

  const CategorySource(this.databaseValue);

  final String databaseValue;

  static CategorySource fromDatabaseValue(String? value) {
    return CategorySource.values.firstWhere(
      (source) => source.databaseValue == value,
      orElse: () => CategorySource.unknown,
    );
  }
}
