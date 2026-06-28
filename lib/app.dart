import 'package:flutter/material.dart';

import 'core/services/analytics_service.dart';
import 'core/services/demo_seed_service.dart';
import 'core/services/duplicate_detection_service.dart';
import 'core/services/import_service.dart';
import 'data/dao/category_dao.dart';
import 'data/dao/duplicate_dao.dart';
import 'data/dao/import_file_dao.dart';
import 'data/dao/task_dao.dart';
import 'data/dao/transaction_dao.dart';
import 'data/local/app_database.dart';
import 'presentation/routes/app_routes.dart';
import 'presentation/theme/app_theme.dart';

class WhereMyMoneyApp extends StatefulWidget {
  const WhereMyMoneyApp({
    super.key,
    this.database,
    this.initialRoute = AppRoutes.taskList,
  });

  final AppDatabase? database;
  final String initialRoute;

  @override
  State<WhereMyMoneyApp> createState() => _WhereMyMoneyAppState();
}

class _WhereMyMoneyAppState extends State<WhereMyMoneyApp> {
  late final AppDependencies _dependencies;
  late final bool _ownsDatabase;

  @override
  void initState() {
    super.initState();
    final database = widget.database ?? AppDatabase();
    _ownsDatabase = widget.database == null;
    _dependencies = AppDependencies(database: database);
  }

  @override
  void dispose() {
    if (_ownsDatabase) {
      _dependencies.database.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: _dependencies,
      child: MaterialApp(
        title: 'WHERE’S MY MONEY',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        initialRoute: widget.initialRoute,
        onGenerateRoute: AppRoutes.onGenerateRoute,
      ),
    );
  }
}

class AppDependencies {
  AppDependencies({
    required this.database,
  })  : taskDao = TaskDao(database),
        importFileDao = ImportFileDao(database),
        categoryDao = CategoryDao(database),
        transactionDao = TransactionDao(database),
        duplicateDao = DuplicateDao(database),
        importService = ImportService(appDatabase: database),
        duplicateDetectionService =
            DuplicateDetectionService(appDatabase: database),
        analyticsService = AnalyticsService(appDatabase: database) {
    demoSeedService = DemoSeedService(
      taskDao: taskDao,
      importFileDao: importFileDao,
      transactionDao: transactionDao,
      duplicateDetectionService: duplicateDetectionService,
    );
  }

  final AppDatabase database;
  final TaskDao taskDao;
  final ImportFileDao importFileDao;
  final CategoryDao categoryDao;
  final TransactionDao transactionDao;
  final DuplicateDao duplicateDao;
  final ImportService importService;
  final DuplicateDetectionService duplicateDetectionService;
  final AnalyticsService analyticsService;
  late final DemoSeedService demoSeedService;
}

class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.dependencies,
    required super.child,
  });

  final AppDependencies dependencies;

  static AppDependencies of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope was not found in the widget tree.');
    return scope!.dependencies;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return dependencies != oldWidget.dependencies;
  }
}
