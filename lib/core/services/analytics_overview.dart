class AnalyticsOverview {
  const AnalyticsOverview({
    required this.totalExpenseCent,
    required this.totalIncomeCent,
    required this.netOutflowCent,
    required this.transactionCount,
    required this.expenseCount,
    required this.incomeCount,
    required this.suspectedDuplicateCount,
    required this.unhandledDuplicateGroupCount,
    required this.importFileCount,
    required this.failedImportFileCount,
    required this.partialSuccessImportFileCount,
    required this.pendingImportFileCount,
    required this.taskStartDate,
    required this.taskEndDate,
  });

  final int totalExpenseCent;
  final int totalIncomeCent;
  final int netOutflowCent;
  final int transactionCount;
  final int expenseCount;
  final int incomeCount;
  final int suspectedDuplicateCount;
  final int unhandledDuplicateGroupCount;
  final int importFileCount;
  final int failedImportFileCount;
  final int partialSuccessImportFileCount;
  final int pendingImportFileCount;
  final DateTime? taskStartDate;
  final DateTime? taskEndDate;
}
