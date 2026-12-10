import 'database_connection_native.dart' if (dart.library.html) 'database_connection_web.dart';

export 'database_connection_native.dart' if (dart.library.html) 'database_connection_web.dart' show DatabaseConnection;