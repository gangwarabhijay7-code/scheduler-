import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io' show File, Directory;

part 'database_connection_native.g.dart';

/// Native database connection using SQLite
@DriftDatabase(tables: [], daos: [])
class DatabaseConnection extends _$DatabaseConnection {
  DatabaseConnection(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 1;

  static QueryExecutor openConnection() {
    return _openNativeConnection();
  }

  static QueryExecutor _openNativeConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'scheduler.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }
}