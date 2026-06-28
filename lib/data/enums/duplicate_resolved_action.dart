enum DuplicateResolvedAction {
  none('none'),
  keepAll('keep_all'),
  deleteSelected('delete_selected'),
  cancelMark('cancel_mark');

  const DuplicateResolvedAction(this.databaseValue);

  final String databaseValue;

  static DuplicateResolvedAction fromDatabaseValue(String? value) {
    return DuplicateResolvedAction.values.firstWhere(
      (action) => action.databaseValue == value,
      orElse: () => DuplicateResolvedAction.none,
    );
  }
}
