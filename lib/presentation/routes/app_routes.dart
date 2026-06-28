import 'package:flutter/material.dart';

import '../pages/create_task_page.dart';
import '../pages/dashboard_page.dart';
import '../pages/duplicate_groups_page.dart';
import '../pages/import_bill_page.dart';
import '../pages/import_queue_page.dart';
import '../pages/privacy_page.dart';
import '../pages/task_detail_page.dart';
import '../pages/task_list_page.dart';
import '../pages/transaction_list_page.dart';

class AppRoutes {
  const AppRoutes._();

  static const String taskList = '/';
  static const String createTask = '/tasks/create';
  static const String taskDetail = '/tasks/detail';
  static const String dashboard = '/tasks/dashboard';
  static const String importBill = '/tasks/import';
  static const String importQueue = '/tasks/import-queue';
  static const String transactions = '/tasks/transactions';
  static const String duplicates = '/tasks/duplicates';
  static const String privacy = '/privacy';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    return MaterialPageRoute(
      settings: settings,
      builder: (context) {
        switch (settings.name) {
          case taskList:
            return const TaskListPage();
          case createTask:
            return const CreateTaskPage();
          case taskDetail:
            return TaskDetailPage(taskId: settings.arguments as String?);
          case dashboard:
            return DashboardPage(taskId: settings.arguments as String?);
          case importBill:
            return ImportBillPage(taskId: settings.arguments as String?);
          case importQueue:
            return ImportQueuePage(taskId: settings.arguments as String?);
          case transactions:
            return TransactionListPage(taskId: settings.arguments as String?);
          case duplicates:
            return DuplicateGroupsPage(taskId: settings.arguments as String?);
          case privacy:
            return const PrivacyPage();
          default:
            return const TaskListPage();
        }
      },
    );
  }
}
