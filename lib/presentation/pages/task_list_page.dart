import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/models/task_model.dart';
import '../routes/app_routes.dart';
import '../utils/formatters.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_state.dart';
import '../widgets/loading_state.dart';

class TaskListPage extends StatefulWidget {
  const TaskListPage({super.key});

  @override
  State<TaskListPage> createState() => _TaskListPageState();
}

class _TaskListPageState extends State<TaskListPage> {
  late Future<List<TaskModel>> _tasksFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadTasks();
  }

  void _loadTasks() {
    _tasksFuture = AppScope.of(context).taskDao.findAllActive();
  }

  Future<void> _openCreateTask() async {
    await Navigator.of(context).pushNamed(AppRoutes.createTask);
    if (!mounted) {
      return;
    }
    setState(_loadTasks);
  }

  Future<void> _seedDemoData() async {
    final taskId = await AppScope.of(context).demoSeedService.seedDemoTask();
    if (!mounted) {
      return;
    }
    setState(_loadTasks);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已生成演示数据')),
    );
    await Navigator.of(context).pushNamed(
      AppRoutes.taskDetail,
      arguments: taskId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('WHERE’S MY MONEY'),
            Text(
              '我的钱去哪了？',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w400),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '生成演示数据',
            onPressed: _seedDemoData,
            icon: const Icon(Icons.auto_awesome_outlined),
          ),
        ],
      ),
      body: FutureBuilder<List<TaskModel>>(
        future: _tasksFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const LoadingState();
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '任务加载失败',
              onRetry: () => setState(_loadTasks),
            );
          }

          final tasks = snapshot.data ?? const [];
          if (tasks.isEmpty) {
            return EmptyState(
              title: '还没有资金复盘任务',
              description: '创建一个任务，开始看看你的钱去哪了',
              buttonText: '创建第一个任务',
              icon: Icons.account_balance_wallet_outlined,
              onPressed: _openCreateTask,
            );
          }

          return RefreshIndicator(
            onRefresh: () async => setState(_loadTasks),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: tasks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final task = tasks[index];
                return Card(
                  child: ListTile(
                    title: Text(task.name),
                    subtitle: Text(
                      '${formatDate(task.startDate)} - ${formatDate(task.endDate)}\n更新于 ${formatDateTime(task.updatedAt)}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.taskDetail,
                        arguments: task.id,
                      );
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: '创建任务',
        onPressed: _openCreateTask,
        child: const Icon(Icons.add),
      ),
    );
  }
}
