import 'dart:io';

import 'package:sqflite/sqflite.dart' show DatabaseFactory;

import 'qz_log_level.dart';

/// Global configuration of QzLog. Apply it with `QzLog.configure`.
///
/// ```dart
/// await QzLog.configure(
///   const QzLogConfig(
///     minLevel: QzLogLevel.info,
///     maxEntries: 5000,
///     maxAge: Duration(days: 30),
///     printToConsole: true,
///   ),
/// );
/// ```
class QzLogConfig {
  /// Creates a configuration. Every field has a sensible default.
  const QzLogConfig({
    this.minLevel = QzLogLevel.debug,
    this.maxEntries,
    this.maxAge,
    this.printToConsole = false,
    this.databaseName = defaultDatabaseName,
    this.databasePath,
    this.databaseFactory,
    this.exportDirectory,
    this.exportFolderName = defaultExportFolderName,
  })  : assert(maxEntries == null || maxEntries > 0,
            'maxEntries must be greater than zero'),
        assert(databaseName != '', 'databaseName must not be empty');

  /// Default name of the SQLite database file.
  static const defaultDatabaseName = 'qz_log.db';

  /// Default name of the folder that receives exported files.
  static const defaultExportFolderName = 'QzLog';

  /// Entries less severe than this level are ignored (not stored nor printed).
  final QzLogLevel minLevel;

  /// Maximum number of entries kept in the database. When the limit is
  /// exceeded the oldest entries are removed. `null` means unlimited.
  final int? maxEntries;

  /// Entries older than this are removed automatically. `null` keeps entries
  /// forever.
  final Duration? maxAge;

  /// Whether entries are also printed to the debug console using
  /// `dart:developer`'s `log`.
  final bool printToConsole;

  /// Name of the SQLite database file, created inside the platform's default
  /// databases directory. Ignored when [databasePath] is set.
  final String databaseName;

  /// Full path of the SQLite database. Overrides [databaseName]. Use
  /// `inMemoryDatabasePath` (from `sqflite`) to keep logs only in memory.
  final String? databasePath;

  /// Database factory to use. Defaults to the `sqflite` factory.
  ///
  /// On Windows and Linux (and in unit tests) pass `databaseFactoryFfi` from
  /// `package:sqflite_common_ffi`.
  final DatabaseFactory? databaseFactory;

  /// Directory where exported files are written. When `null`, a folder named
  /// [exportFolderName] is created inside:
  ///
  /// * Android: the app-specific external storage directory
  ///   (`Android/data/<package>/files`), which needs no permission;
  /// * other platforms: the application documents directory.
  final Directory? exportDirectory;

  /// Name of the folder created inside the default export location. Ignored
  /// when [exportDirectory] is set.
  final String exportFolderName;

  /// Returns a copy of this configuration with the given fields replaced.
  QzLogConfig copyWith({
    QzLogLevel? minLevel,
    int? maxEntries,
    Duration? maxAge,
    bool? printToConsole,
    String? databaseName,
    String? databasePath,
    DatabaseFactory? databaseFactory,
    Directory? exportDirectory,
    String? exportFolderName,
  }) =>
      QzLogConfig(
        minLevel: minLevel ?? this.minLevel,
        maxEntries: maxEntries ?? this.maxEntries,
        maxAge: maxAge ?? this.maxAge,
        printToConsole: printToConsole ?? this.printToConsole,
        databaseName: databaseName ?? this.databaseName,
        databasePath: databasePath ?? this.databasePath,
        databaseFactory: databaseFactory ?? this.databaseFactory,
        exportDirectory: exportDirectory ?? this.exportDirectory,
        exportFolderName: exportFolderName ?? this.exportFolderName,
      );
}
