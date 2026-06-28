import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'database_constants.dart';

class AppDatabase {
  AppDatabase({
    DatabaseFactory? databaseFactory,
    String? databasePath,
    String? schemaSql,
  })  : _databaseFactory = databaseFactory,
        _databasePath = databasePath,
        _schemaSql = schemaSql;

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  final String? _schemaSql;

  Database? _database;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) {
      return existing;
    }

    final opened = await _open();
    _database = opened;
    return opened;
  }

  Future<void> close() async {
    final existing = _database;
    if (existing == null) {
      return;
    }

    await existing.close();
    _database = null;
  }

  Future<Database> _open() async {
    final factory = _databaseFactory ?? databaseFactory;
    final path = _databasePath ??
        p.join(await getDatabasesPath(), DatabaseConstants.databaseName);

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: DatabaseConstants.databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _executeSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          await _runMigrations(db, oldVersion, newVersion);
        },
        onOpen: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
      ),
    );
  }

  Future<void> _executeSchema(Database db) async {
    final schema = await _loadSchemaSql();
    final statements = _splitSqlStatements(schema);
    final batch = db.batch();

    for (final statement in statements) {
      batch.execute(statement);
    }

    await batch.commit(noResult: true);
  }

  Future<String> _loadSchemaSql() async {
    final override = _schemaSql;
    if (override != null) {
      return override;
    }

    return rootBundle.loadString(DatabaseConstants.schemaAssetPath);
  }

  Future<void> _runMigrations(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Reserved for future schema migrations.
  }

  List<String> _splitSqlStatements(String sql) {
    final withoutLineComments = sql
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('--'))
        .join('\n');

    return withoutLineComments
        .split(';')
        .map((statement) => statement.trim())
        .where((statement) => statement.isNotEmpty)
        .toList(growable: false);
  }
}
