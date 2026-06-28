import 'package:flutter/material.dart';

import '../../app.dart';
import '../../data/models/task_model.dart';
import '../routes/app_routes.dart';
import '../utils/formatters.dart';

class CreateTaskPage extends StatefulWidget {
  const CreateTaskPage({
    super.key,
    this.initialStartDate,
    this.initialEndDate,
  });

  final DateTime? initialStartDate;
  final DateTime? initialEndDate;

  @override
  State<CreateTaskPage> createState() => _CreateTaskPageState();
}

class _CreateTaskPageState extends State<CreateTaskPage> {
  final TextEditingController _nameController = TextEditingController();
  late DateTime _startDate;
  late DateTime _endDate;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = widget.initialStartDate ?? DateTime(now.year, now.month);
    _endDate = widget.initialEndDate ?? DateTime(now.year, now.month + 1, 0);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_startDate.isAfter(_endDate)) {
      setState(() {
        _errorText = '开始日期不能晚于结束日期';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final now = DateTime.now().toUtc();
    final taskId = 'task_${now.microsecondsSinceEpoch}';
    final trimmedName = _nameController.text.trim();
    final task = TaskModel(
      id: taskId,
      name: trimmedName.isEmpty ? _defaultTaskName() : trimmedName,
      startDate: _startDate,
      endDate: _endDate,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await AppScope.of(context).taskDao.create(task);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.taskDetail,
        arguments: taskId,
      );
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
        _errorText = '任务创建失败，请稍后重试';
      });
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final current = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) {
      return;
    }

    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('创建统计任务')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: '任务名称',
              helperText: '留空时将自动生成名称，例如 2026 年 6 月消费复盘',
            ),
          ),
          const SizedBox(height: 16),
          _DateTile(
            title: '开始日期',
            date: _startDate,
            onTap: () => _pickDate(isStart: true),
          ),
          const SizedBox(height: 12),
          _DateTile(
            title: '结束日期',
            date: _endDate,
            onTap: () => _pickDate(isStart: false),
          ),
          if (_errorText != null) ...[
            const SizedBox(height: 16),
            Text(
              _errorText!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: const Text('保存'),
          ),
        ],
      ),
    );
  }

  String _defaultTaskName() {
    return '${_startDate.year} 年 ${_startDate.month} 月消费复盘';
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.title,
    required this.date,
    required this.onTap,
  });

  final String title;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: Text(title),
        subtitle: Text(formatDate(date)),
        trailing: const Icon(Icons.calendar_month_outlined),
        onTap: onTap,
      ),
    );
  }
}
