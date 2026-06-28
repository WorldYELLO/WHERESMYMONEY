class UnsetValue {
  const UnsetValue();
}

const unsetValue = UnsetValue();

DateTime dateTimeFromDb(Object? value) {
  if (value is! String || value.isEmpty) {
    throw FormatException('Expected a non-empty ISO 8601 datetime string.');
  }

  return DateTime.parse(value).toUtc();
}

DateTime? nullableDateTimeFromDb(Object? value) {
  if (value == null) {
    return null;
  }

  return dateTimeFromDb(value);
}

String dateTimeToDb(DateTime value) {
  return value.toUtc().toIso8601String();
}

String? nullableDateTimeToDb(DateTime? value) {
  return value == null ? null : dateTimeToDb(value);
}

DateTime dateOnlyFromDb(Object? value) {
  if (value is! String || value.isEmpty) {
    throw FormatException('Expected a non-empty date string.');
  }

  return DateTime.parse(value);
}

String dateOnlyToDb(DateTime value) {
  final month = value.month.toString().padLeft(2, '0');
  final day = value.day.toString().padLeft(2, '0');
  return '${value.year}-$month-$day';
}

bool boolFromDb(Object? value) {
  if (value is bool) {
    return value;
  }

  if (value is num) {
    return value != 0;
  }

  return false;
}

int boolToDb(bool value) {
  return value ? 1 : 0;
}
