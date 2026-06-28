import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/services/analytics_result.dart';
import '../../core/services/category_spending_summary.dart';
import '../../core/services/channel_spending_summary.dart';
import '../../core/services/large_expense_item.dart';
import '../../core/services/platform_spending_summary.dart';
import '../../core/services/trend_point.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/loading_state.dart';
import '../widgets/section_card.dart';
import '../widgets/summary_card.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.taskId,
  });

  final String? taskId;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<AnalyticsResult?> _dashboardFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final taskId = widget.taskId;
    _dashboardFuture = taskId == null
        ? Future.value(null)
        : AppScope.of(context).analyticsService.getDashboard(taskId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: FutureBuilder<AnalyticsResult?>(
        future: _dashboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState();
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '统计数据加载失败',
              onRetry: () => setState(_reload),
            );
          }

          final result = snapshot.data;
          if (result == null) {
            return const ErrorState(message: '缺少任务信息');
          }

          if (result.overview.transactionCount == 0) {
            return EmptyState(
              title: '当前任务暂无交易数据',
              description: '导入账单或添加演示数据后，这里会展示资金流动总览',
              icon: Icons.query_stats_outlined,
              buttonText: '刷新',
              onPressed: () => setState(_reload),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _OverviewGrid(result: result),
                if (result.warnings.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Warnings(warnings: result.warnings),
                ],
                const SizedBox(height: 12),
                SectionCard(
                  title: '分类支出 Top 5',
                  icon: Icons.category_outlined,
                  child: _CategoryList(
                    items: result.categorySummaries.take(5).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: '支付渠道汇总',
                  icon: Icons.account_balance_wallet_outlined,
                  child: _ChannelList(items: result.channelSummaries),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: '消费平台 Top 5',
                  icon: Icons.storefront_outlined,
                  child: _PlatformList(
                    items: result.platformSummaries.take(5).toList(),
                  ),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: '每日趋势',
                  icon: Icons.show_chart_outlined,
                  child: _TrendList(points: result.dailyTrend),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: '每月趋势',
                  icon: Icons.calendar_month_outlined,
                  child: _TrendList(points: result.monthlyTrend),
                ),
                const SizedBox(height: 12),
                SectionCard(
                  title: '大额支出',
                  icon: Icons.priority_high_outlined,
                  child: _LargeExpenseList(items: result.largeExpenses),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OverviewGrid extends StatelessWidget {
  const _OverviewGrid({required this.result});

  final AnalyticsResult result;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SummaryCard(
          title: '总支出',
          value: formatMoney(result.overview.totalExpenseCent),
          icon: Icons.arrow_upward,
          accentColor: AppColors.expense,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SummaryCard(
                title: '总收入',
                value: formatMoney(result.overview.totalIncomeCent),
                icon: Icons.arrow_downward,
                accentColor: AppColors.income,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SummaryCard(
                title: '净流出',
                value: formatMoney(result.overview.netOutflowCent),
                icon: Icons.swap_vert,
                accentColor: AppColors.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Warnings extends StatelessWidget {
  const _Warnings({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: warnings
              .map(
                (warning) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(warning)),
                    ],
                  ),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({required this.items});

  final List<CategorySpendingSummary> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text('暂无分类支出数据');
    }

    return Column(
      children: items
          .map(
            (item) => _ProgressRow(
              title: item.categoryName,
              amountCent: item.totalExpenseCent,
              percentage: item.percentage,
            ),
          )
          .toList(),
    );
  }
}

class _ChannelList extends StatelessWidget {
  const _ChannelList({required this.items});

  final List<ChannelSpendingSummary> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text('暂无支付渠道数据');
    }

    return Column(
      children: items
          .map(
            (item) => _ProgressRow(
              title: paymentChannelLabel(item.paymentChannel),
              amountCent: item.totalExpenseCent,
              percentage: item.percentage,
            ),
          )
          .toList(),
    );
  }
}

class _PlatformList extends StatelessWidget {
  const _PlatformList({required this.items});

  final List<PlatformSpendingSummary> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text('暂无消费平台数据');
    }

    return Column(
      children: items
          .map(
            (item) => _ProgressRow(
              title: platformLabel(item.platform),
              amountCent: item.totalExpenseCent,
              percentage: item.percentage,
            ),
          )
          .toList(),
    );
  }
}

class _ProgressRow extends StatelessWidget {
  const _ProgressRow({
    required this.title,
    required this.amountCent,
    required this.percentage,
  });

  final String title;
  final int amountCent;
  final double percentage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title)),
              Text(formatMoney(amountCent)),
              const SizedBox(width: 8),
              Text('${(percentage * 100).toStringAsFixed(1)}%'),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: percentage.clamp(0.0, 1.0).toDouble()),
        ],
      ),
    );
  }
}

class _TrendList extends StatelessWidget {
  const _TrendList({required this.points});

  final List<TrendPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const Text('暂无趋势数据');
    }
    final maxExpense = points
        .map((point) => point.expenseCent)
        .fold<int>(0, (max, value) => value > max ? value : max);

    return Column(
      children: points
          .map(
            (point) => _ProgressRow(
              title: point.date ?? point.month ?? '-',
              amountCent: point.expenseCent,
              percentage: maxExpense == 0 ? 0 : point.expenseCent / maxExpense,
            ),
          )
          .toList(),
    );
  }
}

class _LargeExpenseList extends StatelessWidget {
  const _LargeExpenseList({required this.items});

  final List<LargeExpenseItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text('暂无大额支出');
    }

    return Column(
      children: items
          .map(
            (item) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.merchant ?? '未知商户'),
              subtitle: Text(item.description ?? item.categoryName ?? '无备注'),
              trailing: Text(formatMoney(item.amountCent)),
            ),
          )
          .toList(),
    );
  }
}
