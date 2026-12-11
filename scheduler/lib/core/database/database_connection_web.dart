// This file is only compiled for web (dart.library.html is available)
// ignore: avoid_web_libraries_in_flutter
import 'package:drift/drift.dart';
import 'package:drift/web.dart';

part 'database_connection_web.g.dart';

/// Web database connection using IndexedDB
@DriftDatabase(tables: [], daos: [])
class DatabaseConnection extends _$DatabaseConnection {
  DatabaseConnection(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 1;

  static QueryExecutor openConnection() {
    return _openWebConnection();
  }

  static QueryExecutor _openWebConnection() {
    // Use WebDatabase with IndexedDB for persistence
    return WebDatabase('scheduler_db');
  }
}