import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wheres_my_money/app.dart';
import 'package:wheres_my_money/data/dao/task_dao.dart';
import 'package:wheres_my_money/data/local/app_database.dart';
import 'package:wheres_my_money/data/models/task_model.dart';
import 'package:wheres_my_money/presentation/pages/create_task_page.dart';
import 'package:wheres_my_money/presentation/pages/dashboard_page.dart';
import 'package:wheres_my_money/presentation/routes/app_routes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase appDatabase;

  setUp(() async {
    final schemaSql = File('database/schema.sql').readAsStringSync();
    appDatabase = AppDatabase(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
      schemaSql: schemaSql,
    );
    await appDatabase.database;
  });

  tearDown(() async {
    await appDatabase.close();
  });

  testWidgets('task list shows empty state', (tester) async {
    await tester.pumpWidget(WhereMyMoneyApp(database: appDatabase));
    await _pumpUntil(tester, find.text('还没有资金复盘任务'));

    expect(find.text('还没有资金复盘任务'), findsOneWidget);
    expect(find.text('创建一个任务，开始看看你的钱去哪了'), findsOneWidget);
    expect(find.text('创建第一个任务'), findsOneWidget);
  });

  testWidgets('create task form validates date range', (tester) async {
    await tester.pumpWidget(
      AppScope(
        dependencies: AppDependencies(database: appDatabase),
        child: MaterialApp(
          home: CreateTaskPage(
            initialStartDate: DateTime(2026, 7),
            initialEndDate: DateTime(2026, 6, 30),
          ),
        ),
      ),
    );

    await tester.tap(find.text('保存'));
    await _pumpUntil(tester, find.text('开始日期不能晚于结束日期'));

    expect(find.text('开始日期不能晚于结束日期'), findsOneWidget);
  });

  testWidgets('create task succeeds and navigates to detail', (tester) async {
    await tester.pumpWidget(
      AppScope(
        dependencies: AppDependencies(database: appDatabase),
        child: MaterialApp(
          home: const CreateTaskPage(),
          onGenerateRoute: (settings) {
            if (settings.name == AppRoutes.taskDetail) {
              return MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: Text('detail:${settings.arguments}'),
                ),
              );
            }

            return MaterialPageRoute<void>(
              builder: (_) => const CreateTaskPage(),
            );
          },
        ),
      ),
    );

    await _pumpUntil(tester, find.text('创建统计任务'));
    await tester.enterText(find.byType(TextField), '测试消费复盘');
    await tester.tap(find.text('保存'));
    await _pumpUntil(tester, find.textContaining('detail:'));

    final tasks = await tester.runAsync<List<TaskModel>>(() async {
      return TaskDao(appDatabase).findAllActive();
    });
    expect(tasks, isNotNull);
    expect(tasks!.single.name, '测试消费复盘');

    await _pumpUntil(tester, find.text('detail:${tasks.single.id}'));
    expect(find.text('detail:${tasks.single.id}'), findsOneWidget);
  });

  testWidgets('dashboard shows empty state without transactions',
      (tester) async {
    await tester.runAsync(() async {
      await TaskDao(appDatabase).create(
        TaskModel(
          id: 'task_empty',
          name: '空任务',
          startDate: DateTime(2026, 6),
          endDate: DateTime(2026, 6, 30),
          createdAt: DateTime.utc(2026, 6, 28),
          updatedAt: DateTime.utc(2026, 6, 28),
        ),
      );
    });

    await tester.pumpWidget(
      AppScope(
        dependencies: AppDependencies(database: appDatabase),
        child: const MaterialApp(
          home: DashboardPage(taskId: 'task_empty'),
        ),
      ),
    );
    await _pumpUntil(tester, find.text('当前任务暂无交易数据'));

    expect(find.text('当前任务暂无交易数据'), findsOneWidget);
  });

  testWidgets('dashboard shows demo spending summaries', (tester) async {
    final dependencies = AppDependencies(database: appDatabase);
    final taskId = await tester.runAsync(() async {
      return dependencies.demoSeedService.seedDemoTask();
    });

    await tester.pumpWidget(
      AppScope(
        dependencies: dependencies,
        child: MaterialApp(
          home: DashboardPage(taskId: taskId),
        ),
      ),
    );
    await _pumpUntil(tester, find.text('总支出'));

    expect(find.text('总支出'), findsOneWidget);
    expect(find.text('¥1516.30'), findsOneWidget);
    expect(find.text('分类支出 Top 5'), findsOneWidget);
    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('支付渠道汇总'), findsOneWidget);
    expect(find.text('微信'), findsOneWidget);
  });
}

Future<void> _pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 80; i++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    });
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  final texts = tester.widgetList<Text>(find.byType(Text)).map((text) {
    final data = text.data;
    return data ?? text.textSpan?.toPlainText() ?? '<rich text>';
  }).join(' | ');
  throw TestFailure(
      'Timed out waiting for $finder. Current text widgets: $texts');
}
