import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/enums/payment_channel.dart';
import '../../data/enums/transaction_direction.dart';
import '../../data/enums/transaction_source.dart';
import '../../data/models/category_model.dart';
import '../../data/models/transaction_model.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/loading_state.dart';

class TransactionListPage extends StatefulWidget {
  const TransactionListPage({
    super.key,
    required this.taskId,
  });

  final String? taskId;

  @override
  State<TransactionListPage> createState() => _TransactionListPageState();
}

class _TransactionListPageState extends State<TransactionListPage> {
  late Future<_TransactionPageData> _dataFuture;
  String _categoryId = 'all';
  String _source = 'all';
  String _paymentChannel = 'all';
  String _direction = 'all';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final taskId = widget.taskId;
    if (taskId == null) {
      _dataFuture = Future.value(const _TransactionPageData.empty());
      return;
    }
    final dependencies = AppScope.of(context);
    _dataFuture = Future.wait([
      dependencies.transactionDao.findByTaskId(
        taskId,
        categoryId: _categoryId == 'all' ? null : _categoryId,
        source: _source == 'all'
            ? null
            : TransactionSource.fromDatabaseValue(_source),
        paymentChannel: _paymentChannel == 'all'
            ? null
            : PaymentChannel.fromDatabaseValue(_paymentChannel),
        direction: _direction == 'all'
            ? null
            : TransactionDirection.fromDatabaseValue(_direction),
        limit: 500,
      ),
      dependencies.categoryDao.findAllActive(),
    ]).then(
      (values) => _TransactionPageData(
        transactions: values[0] as List<TransactionModel>,
        categories: values[1] as List<CategoryModel>,
      ),
    );
  }

  Future<void> _changeCategory(
    TransactionModel transaction,
    List<CategoryModel> categories,
  ) async {
    final transactionDao = AppScope.of(context).transactionDao;
    final selected = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: categories
              .map(
                (category) => ListTile(
                  title: Text(category.name),
                  trailing: transaction.categoryId == category.id
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.of(context).pop(category.id),
                ),
              )
              .toList(),
        ),
      ),
    );
    if (selected == null) {
      return;
    }

    await transactionDao.updateCategory(
      transaction.id,
      selected,
    );
    if (!mounted) {
      return;
    }
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('交易分类已更新')),
    );
  }

  Future<void> _deleteTransaction(TransactionModel transaction) async {
    final transactionDao = AppScope.of(context).transactionDao;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除交易？'),
        content: const Text('交易将被软删除，统计结果会自动排除该记录。'),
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

    await transactionDao.softDelete(transaction.id);
    if (!mounted) {
      return;
    }
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('交易已删除')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.taskId == null) {
      return const Scaffold(body: ErrorState(message: '缺少任务信息'));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('交易列表')),
      body: FutureBuilder<_TransactionPageData>(
        future: _dataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState();
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '交易列表加载失败',
              onRetry: () => setState(_reload),
            );
          }

          final data = snapshot.data ?? const _TransactionPageData.empty();
          return Column(
            children: [
              _Filters(
                categories: data.categories,
                categoryId: _categoryId,
                source: _source,
                paymentChannel: _paymentChannel,
                direction: _direction,
                onCategoryChanged: (value) => setState(() {
                  _categoryId = value;
                  _reload();
                }),
                onSourceChanged: (value) => setState(() {
                  _source = value;
                  _reload();
                }),
                onPaymentChannelChanged: (value) => setState(() {
                  _paymentChannel = value;
                  _reload();
                }),
                onDirectionChanged: (value) => setState(() {
                  _direction = value;
                  _reload();
                }),
              ),
              Expanded(
                child: data.transactions.isEmpty
                    ? EmptyState(
                        title: '暂无交易',
                        description: '导入账单后，这里会按时间倒序展示交易明细',
                        icon: Icons.receipt_long_outlined,
                        buttonText: '刷新',
                        onPressed: () => setState(_reload),
                      )
                    : RefreshIndicator(
                        onRefresh: () async => setState(_reload),
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: data.transactions.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final transaction = data.transactions[index];
                            return _TransactionTile(
                              transaction: transaction,
                              categoryName:
                                  data.categoryName(transaction.categoryId),
                              onChangeCategory: () =>
                                  _changeCategory(transaction, data.categories),
                              onDelete: () => _deleteTransaction(transaction),
                            );
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.categories,
    required this.categoryId,
    required this.source,
    required this.paymentChannel,
    required this.direction,
    required this.onCategoryChanged,
    required this.onSourceChanged,
    required this.onPaymentChannelChanged,
    required this.onDirectionChanged,
  });

  final List<CategoryModel> categories;
  final String categoryId;
  final String source;
  final String paymentChannel;
  final String direction;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<String> onSourceChanged;
  final ValueChanged<String> onPaymentChannelChanged;
  final ValueChanged<String> onDirectionChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _DropdownFilter(
            label: '分类',
            value: categoryId,
            items: [
              const DropdownMenuItem(value: 'all', child: Text('全部分类')),
              ...categories.map(
                (category) => DropdownMenuItem(
                  value: category.id,
                  child: Text(category.name),
                ),
              ),
            ],
            onChanged: onCategoryChanged,
          ),
          _DropdownFilter(
            label: '来源',
            value: source,
            items: [
              const DropdownMenuItem(value: 'all', child: Text('全部来源')),
              ...TransactionSource.values.map(
                (value) => DropdownMenuItem(
                  value: value.databaseValue,
                  child: Text(sourceLabel(value)),
                ),
              ),
            ],
            onChanged: onSourceChanged,
          ),
          _DropdownFilter(
            label: '支付渠道',
            value: paymentChannel,
            items: [
              const DropdownMenuItem(value: 'all', child: Text('全部渠道')),
              ...PaymentChannel.values.map(
                (value) => DropdownMenuItem(
                  value: value.databaseValue,
                  child: Text(paymentChannelLabel(value)),
                ),
              ),
            ],
            onChanged: onPaymentChannelChanged,
          ),
          _DropdownFilter(
            label: '收支',
            value: direction,
            items: [
              const DropdownMenuItem(value: 'all', child: Text('全部收支')),
              ...TransactionDirection.values.map(
                (value) => DropdownMenuItem(
                  value: value.databaseValue,
                  child: Text(directionLabel(value)),
                ),
              ),
            ],
            onChanged: onDirectionChanged,
          ),
        ],
      ),
    );
  }
}

class _DropdownFilter extends StatelessWidget {
  const _DropdownFilter({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<DropdownMenuItem<String>> items;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: items,
        onChanged: (value) {
          if (value != null) {
            onChanged(value);
          }
        },
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.transaction,
    required this.categoryName,
    required this.onChangeCategory,
    required this.onDelete,
  });

  final TransactionModel transaction;
  final String categoryName;
  final VoidCallback onChangeCategory;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final amountColor = switch (transaction.direction) {
      TransactionDirection.income => Colors.green,
      TransactionDirection.expense => Colors.blueGrey,
      TransactionDirection.transfer => Colors.grey,
    };

    return Card(
      child: ListTile(
        title: Text(transaction.merchant ?? transaction.description ?? '未知交易'),
        subtitle: Text(
          '${formatDateTime(transaction.transactionTime)}\n'
          '${directionLabel(transaction.direction)} · $categoryName · ${sourceLabel(transaction.source)} · ${paymentChannelLabel(transaction.paymentChannel)}\n'
          '${platformLabel(transaction.platform)} · ${transaction.description ?? transaction.rawDescription ?? '无备注'}',
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatMoney(transaction.amountCent),
              style: TextStyle(color: amountColor, fontWeight: FontWeight.w700),
            ),
            if (transaction.isDuplicateSuspected)
              const Text('疑似重复', style: TextStyle(fontSize: 12)),
          ],
        ),
        onTap: onChangeCategory,
        onLongPress: onDelete,
      ),
    );
  }
}

class _TransactionPageData {
  const _TransactionPageData({
    required this.transactions,
    required this.categories,
  });

  const _TransactionPageData.empty()
      : transactions = const [],
        categories = const [];

  final List<TransactionModel> transactions;
  final List<CategoryModel> categories;

  String categoryName(String categoryId) {
    for (final category in categories) {
      if (category.id == categoryId) {
        return category.name;
      }
    }
    return '其他';
  }
}
