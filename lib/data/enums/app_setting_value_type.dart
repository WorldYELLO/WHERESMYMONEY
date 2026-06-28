enum AppSettingValueType {
  string('string'),
  int('int'),
  bool('bool'),
  json('json');

  const AppSettingValueType(this.databaseValue);

  final String databaseValue;

  static AppSettingValueType fromDatabaseValue(String? value) {
    return AppSettingValueType.values.firstWhere(
      (type) => type.databaseValue == value,
      orElse: () => AppSettingValueType.string,
    );
  }
}
