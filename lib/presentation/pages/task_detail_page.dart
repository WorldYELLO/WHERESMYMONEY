import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/models/task_model.dart';
import '../routes/app_routes.dart';
import '../utils/formatters.dart';
import '../widgets/error_state.dart';
import '../widgets/loading_state.dart';
import '../widgets/section_card.dart';

class TaskDetailPage extends StatefulWidget {
  const TaskDetailPage({
    super.key,
    required this.taskId,
  });

  final String? taskId;

  @override
  State<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<TaskDetailPage> {
  late Future<TaskModel?> _taskFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final taskId = widget.taskId;
    _taskFuture = taskId == null
        ? Future.value(null)
        : AppScope.of(context).taskDao.findById(taskId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('任务详情')),
      body: FutureBuilder<TaskModel?>(
        future: _taskFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState();
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '任务详情加载失败',
              onRetry: () => setState(() {}),
            );
          }

          final task = snapshot.data;
          if (task == null) {
            return const ErrorState(message: '未找到该任务');
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                task.name,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              Text('${formatDate(task.startDate)} - ${formatDate(task.endDate)}'),
              const SizedBox(height: 20),
              _EntryCard(
                title: 'Dashboard 统计总览',
                description: '查看总支出、分类、渠道、平台和趋势概览',
                icon: Icons.dashboard_outlined,
                routeName: AppRoutes.dashboard,
                taskId: task.id,
              ),
              _EntryCard(
                title: '导入账单',
                description: '粘贴微信、支付宝、银行卡或通用 CSV 内容并导入',
                icon: Icons.upload_file_outlined,
                routeName: AppRoutes.importBill,
                taskId: task.id,
              ),
              _EntryCard(
                title: '导入队列',
                description: '查看账单文件解析状态、成功行数和失败原因',
                icon: Icons.fact_check_outlined,
                routeName: AppRoutes.importQueue,
                taskId: task.id,
              ),
              _EntryCard(
                title: '交易列表',
                description: '查看、筛选、改分类和软删除交易',
                icon: Icons.receipt_long_outlined,
                routeName: AppRoutes.transactions,
                taskId: task.id,
              ),
              _EntryCard(
                title: '疑似重复',
                description: '检测并处理跨平台、跨文件的疑似重复交易',
                icon: Icons.content_copy_outlined,
                routeName: AppRoutes.duplicates,
                taskId: task.id,
              ),
              _EntryCard(
                title: '隐私说明',
                description: '了解本地存储、导入边界和隐私保护方式',
                icon: Icons.privacy_tip_outlined,
                routeName: AppRoutes.privacy,
              ),
              const SizedBox(height: 16),
              const Text(
                '所有账单数据默认仅保存在本地设备。',
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.routeName,
    this.taskId,
  });

  final String title;
  final String description;
  final IconData icon;
  final String routeName;
  final String? taskId;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SectionCard(
        title: title,
        icon: icon,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.of(context).pushNamed(routeName, arguments: taskId);
        },
        child: Text(description),
      ),
    );
  }
}
