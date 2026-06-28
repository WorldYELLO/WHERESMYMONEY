import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/enums/import_file_status.dart';
import '../../data/models/import_file_model.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/loading_state.dart';

class ImportQueuePage extends StatefulWidget {
  const ImportQueuePage({
    super.key,
    required this.taskId,
  });

  final String? taskId;

  @override
  State<ImportQueuePage> createState() => _ImportQueuePageState();
}

class _ImportQueuePageState extends State<ImportQueuePage> {
  late Future<List<ImportFileModel>> _filesFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reload();
  }

  void _reload() {
    final taskId = widget.taskId;
    _filesFuture = taskId == null
        ? Future.value(const [])
        : AppScope.of(context).importFileDao.findByTaskId(taskId);
  }

  Future<void> _deleteFile(ImportFileModel file) async {
    final importFileDao = AppScope.of(context).importFileDao;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除导入文件？'),
        content: const Text('删除后，该文件导入的交易也会被软删除。'),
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

    await importFileDao.softDelete(file.id);
    if (!mounted) {
      return;
    }
    setState(_reload);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('导入文件已删除')),
    );
  }

  void _showReparseUnavailable() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('暂未支持重新解析，请重新导入文件。')),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.taskId == null) {
      return const Scaffold(body: ErrorState(message: '缺少任务信息'));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('导入队列')),
      body: FutureBuilder<List<ImportFileModel>>(
        future: _filesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState();
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '导入队列加载失败',
              onRetry: () => setState(_reload),
            );
          }

          final files = snapshot.data ?? const [];
          if (files.isEmpty) {
            return EmptyState(
              title: '还没有导入文件',
              description: '导入微信、支付宝或银行卡 CSV 后，这里会显示解析状态',
              icon: Icons.upload_file_outlined,
              buttonText: '刷新',
              onPressed: () => setState(_reload),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: files.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final file = files[index];
                return _ImportFileCard(
                  file: file,
                  onDelete: () => _deleteFile(file),
                  onReparse: _showReparseUnavailable,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ImportFileCard extends StatelessWidget {
  const _ImportFileCard({
    required this.file,
    required this.onDelete,
    required this.onReparse,
  });

  final ImportFileModel file;
  final VoidCallback onDelete;
  final VoidCallback onReparse;

  @override
  Widget build(BuildContext context) {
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
                    file.fileName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                _StatusChip(status: file.status),
              ],
            ),
            const SizedBox(height: 8),
            Text(
                '${sourceLabel(file.source)} · ${formatDateTime(file.createdAt)}'),
            const SizedBox(height: 8),
            Text(
              '总行数 ${file.totalRows} · 成功 ${file.parsedRows} · 失败 ${file.failedRows}',
            ),
            if (file.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                file.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onReparse,
                  icon: const Icon(Icons.refresh),
                  label: const Text('重新解析'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('删除'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final ImportFileStatus status;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);

    return Chip(
      label: Text(importStatusLabel(status)),
      side: BorderSide(color: color),
      visualDensity: VisualDensity.compact,
    );
  }

  Color _statusColor(ImportFileStatus status) {
    switch (status) {
      case ImportFileStatus.parsed:
        return Colors.green;
      case ImportFileStatus.partialSuccess:
        return Colors.orange;
      case ImportFileStatus.failed:
        return Colors.red;
      case ImportFileStatus.confirmed:
        return Colors.blue;
      case ImportFileStatus.pending:
      case ImportFileStatus.parsing:
        return Colors.grey;
    }
  }
}
