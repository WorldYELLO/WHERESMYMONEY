import 'analytics_overview.dart';
import 'category_spending_summary.dart';
import 'channel_spending_summary.dart';
import 'large_expense_item.dart';
import 'platform_spending_summary.dart';
import 'trend_point.dart';

class AnalyticsResult {
  const AnalyticsResult({
    required this.overview,
    required this.categorySummaries,
    required this.channelSummaries,
    required this.platformSummaries,
    required this.dailyTrend,
    required this.monthlyTrend,
    required this.largeExpenses,
    required this.warnings,
  });

  final AnalyticsOverview overview;
  final List<CategorySpendingSummary> categorySummaries;
  final List<ChannelSpendingSummary> channelSummaries;
  final List<PlatformSpendingSummary> platformSummaries;
  final List<TrendPoint> dailyTrend;
  final List<TrendPoint> monthlyTrend;
  final List<LargeExpenseItem> largeExpenses;
  final List<String> warnings;
}
