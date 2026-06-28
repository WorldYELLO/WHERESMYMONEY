import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/dao/duplicate_dao.dart';
import '../../data/models/transaction_model.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/loading_state.dart';

class DuplicateGroupsPage extends StatefulWidget {
  const DuplicateGroupsPage({
    super.key,
    required this.taskId,
  });

  final String? taskId;

  @override
  State<DuplicateGroupsPage> createState() => _DuplicateGroupsPageState();
}

class _DuplicateGroupsPageState extends State<DuplicateGroupsPage> {
  late Future<List<_DuplicateGroupViewData>> _groupsFuture;
  bool _isDetecting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final taskId = widget.taskId;
    if (taskId == null) {
      _groupsFuture = Future.value(const []);
      return;
    }
    final dependencies = AppScope.of(context);
    _groupsFuture = dependencies.duplicateDao.findOpenByTaskId(taskId).then(
      (groups) async {
        final result = <_DuplicateGroupViewData>[];
        for (final groupWithItems in groups) {
          final transactions = <String, TransactionModel>{};
          for (final item in groupWithItems.items) {
            final transaction =
                await dependencies.transactionDao.findById(item.transactionId);
            if (transaction != null) {
              transactions[item.transactionId] = transaction;
            }
          }
          result.add(
            _DuplicateGroupViewData(
              groupWithItems: groupWithItems,
              transactions: transactions,
            ),
          );
        }
        return result;
      },
    );
  }

  Future<void> _detectAgain() async {
    final taskId = widget.taskId;
    if (taskId == null) {
      return;
    }
    setState(() => _isDetecting = true);
    final result = await AppScope.of(context)
        .duplicateDetectionService
        .detectForTask(taskId);
    if (!mounted) {
      return;
    }
    setState(() {
      _isDetecting = false;
      _reload();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? '检测完成：新增 ${result.createdGroups} 组疑似重复'
              : result.errorMessage ?? '检测失败',
        ),
      ),
    );
  }

  Future<void> _keepAll(String groupId) async {
    await AppScope.of(context).duplicateDetectionService.keepAll(groupId);
    if (!mounted) {
      return;
    }
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已保留全部交易')),
    );
  }

  Future<void> _cancelMark(String groupId) async {
    await AppScope.of(context).duplicateDetectionService.cancelMark(groupId);
    if (!mounted) {
      return;
    }
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已取消疑似重复标记')),
    );
  }

  Future<void> _deleteSelected(
      String groupId, TransactionModel transaction) async {
    final duplicateDetectionService =
        AppScope.of(context).duplicateDetectionService;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条交易？'),
        content: Text(
          '${transaction.merchant ?? transaction.description ?? '该交易'} 将被软删除，统计结果会自动排除。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }

    await duplicateDetectionService.deleteSelected(
      groupId,
      transactionIds: [transaction.id],
    );
    if (!mounted) {
      return;
    }
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已删除选中交易')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.taskId == null) {
      return const Scaffold(body: ErrorState(message: '缺少任务信息'));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('疑似重复'),
        actions: [
          IconButton(
            tooltip: '重新检测',
            onPressed: _isDetecting ? null : _detectAgain,
            icon: _isDetecting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.find_replace_outlined),
          ),
        ],
      ),
      body: FutureBuilder<List<_DuplicateGroupViewData>>(
        future: _groupsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState();
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '疑似重复加载失败',
              onRetry: () => setState(_reload),
            );
          }

          final groups = snapshot.data ?? const [];
          if (groups.isEmpty) {
            return EmptyState(
              title: '暂无待处理疑似重复',
              description: '点击右上角重新检测，或先导入更多账单文件',
              icon: Icons.content_copy_outlined,
              buttonText: '重新检测',
              onPressed: _detectAgain,
            );
          }

          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: groups.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final data = groups[index];
                return _DuplicateGroupCard(
                  data: data,
                  onKeepAll: () => _keepAll(data.groupWithItems.group.id),
                  onCancelMark: () => _cancelMark(data.groupWithItems.group.id),
                  onDeleteTransaction: (transaction) => _deleteSelected(
                    data.groupWithItems.group.id,
                    transaction,
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _DuplicateGroupCard extends StatelessWidget {
  const _DuplicateGroupCard({
    required this.data,
    required this.onKeepAll,
    required this.onCancelMark,
    required this.onDeleteTransaction,
  });

  final _DuplicateGroupViewData data;
  final VoidCallback onKeepAll;
  final VoidCallback onCancelMark;
  final ValueChanged<TransactionModel> onDeleteTransaction;

  @override
  Widget build(BuildContext context) {
    final group = data.groupWithItems.group;
    final transactions = data.groupWithItems.items
        .map((item) => data.transactions[item.transactionId])
        .whereType<TransactionModel>()
        .toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatMoney(group.amountCent ?? 0),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Text('置信度 ${(group.confidence * 100).toStringAsFixed(0)}%'),
              ],
            ),
            const SizedBox(height: 8),
            Text(group.reason ?? '规则匹配为疑似重复交易'),
            const SizedBox(height: 12),
            ...transactions.map(
              (transaction) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                    transaction.merchant ?? transaction.description ?? '未知交易'),
                subtitle: Text(
                  '${formatDateTime(transaction.transactionTime)} · ${sourceLabel(transaction.source)} · ${paymentChannelLabel(transaction.paymentChannel)}\n'
                  '${transaction.description ?? transaction.rawDescription ?? '无备注'}',
                ),
                trailing: TextButton(
                  onPressed: () => onDeleteTransaction(transaction),
                  child: const Text('删除这条'),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: onKeepAll,
                  child: const Text('保留全部'),
                ),
                OutlinedButton(
                  onPressed: onCancelMark,
                  child: const Text('取消标记'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DuplicateGroupViewData {
  const _DuplicateGroupViewData({
    required this.groupWithItems,
    required this.transactions,
  });

  final DuplicateGroupWithItems groupWithItems;
  final Map<String, TransactionModel> transactions;
}
