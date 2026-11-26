import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../model/qz_log_config.dart';
import '../../model/qz_log_filter.dart';
import '../../model/qz_log_level.dart';
import '../../model/qz_log_model.dart';

/// Names and scripts of the QzLog database.
class DatabaseStrings {
  DatabaseStrings._();

  /// Table that stores the logs.
  static const logTable = 'Qzlog';

  /// Current schema version.
  static const version = 2;

  /// Script that creates the logs table (current schema).
  static const logTableScript = 'CREATE TABLE $logTable ('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'createdAt TEXT, '
      'log TEXT, '
      'exception TEXT, '
      "level TEXT NOT NULL DEFAULT 'info', "
      'tag TEXT, '
      'stackTrace TEXT)';

  /// Index used by date filters and by the `maxAge` retention policy.
  static const createdAtIndexScript =
      'CREATE INDEX IF NOT EXISTS idx_qzlog_created_at ON $logTable (createdAt)';
}

/// A SQL `WHERE` clause with its positional arguments.
class SqlWhere {
  /// Creates a clause. [where] is `null` when there is no condition.
  const SqlWhere(this.where, this.args);

  /// The clause without the `WHERE` keyword, or `null`.
  final String? where;

  /// Values bound to the `?` placeholders of [where].
  final List<Object?> args;

  /// Builds the clause that matches [filter], optionally restricted to ids
  /// greater than [afterId].
  factory SqlWhere.fromFilter(QzLogFilter? filter, {int? afterId}) {
    final conditions = <String>[];
    final args = <Object?>[];

    if (afterId != null) {
      conditions.add('id > ?');
      args.add(afterId);
    }

    if (filter != null) {
      final minLevel = filter.minLevel;
      final levels = filter.levels;
      final allowed = QzLogLevel.values.where((level) {
        if (minLevel != null && level < minLevel) return false;
        if (levels != null && !levels.contains(level)) return false;
        return true;
      }).toList();
      if (minLevel != null || levels != null) {
        if (allowed.isEmpty) {
          conditions.add('0');
        } else {
          conditions.add(
            'level IN (${List.filled(allowed.length, '?').join(', ')})',
          );
          args.addAll(allowed.map((level) => level.name));
        }
      }

      if (filter.tag != null) {
        conditions.add('tag = ?');
        args.add(filter.tag);
      }

      final search = filter.search;
      if (search != null && search.isNotEmpty) {
        final pattern = '%${_escapeLike(search)}%';
        conditions.add(
          r"(log LIKE ? ESCAPE '\' OR exception LIKE ? ESCAPE '\')",
        );
        args
          ..add(pattern)
          ..add(pattern);
      }

      if (filter.from != null) {
        conditions.add('createdAt >= ?');
        args.add(formatTimestamp(filter.from!));
      }
      if (filter.to != null) {
        conditions.add('createdAt < ?');
        args.add(formatTimestamp(filter.to!));
      }
    }

    return SqlWhere(
      conditions.isEmpty ? null : conditions.join(' AND '),
      args,
    );
  }

  static String _escapeLike(String value) => value
      .replaceAll(r'\', r'\\')
      .replaceAll('%', r'\%')
      .replaceAll('_', r'\_');
}

/// Formats [dateTime] the way `createdAt` is stored: ISO-8601 in local time.
String formatTimestamp(DateTime dateTime) =>
    dateTime.toLocal().toIso8601String();

/// Low level access to the SQLite database that stores the logs.
class DatabaseHelper {
  DatabaseHelper._();

  static Future<Database>? _database;
  static QzLogConfig _config = const QzLogConfig();

  /// Configuration used to locate and open the database.
  static QzLogConfig get config => _config;

  /// Replaces the configuration. The current connection, if any, is closed so
  /// the next operation opens the database described by [config].
  static Future<void> configure(QzLogConfig config) async {
    await close();
    _config = config;
  }

  /// Closes the database connection. It is reopened on the next operation.
  static Future<void> close() async {
    final current = _database;
    _database = null;
    if (current != null) {
      try {
        await (await current).close();
      } catch (_) {
        // The database failed to open; there is nothing to close.
      }
    }
  }

  /// The opened database. Concurrent callers share the same connection.
  static Future<Database> get database {
    return _database ??= _open().then(
      (db) => db,
      onError: (Object error, StackTrace stackTrace) {
        _database = null;
        Error.throwWithStackTrace(error, stackTrace);
      },
    );
  }

  static Future<Database> _open() async {
    final factory = _config.databaseFactory ?? databaseFactory;
    final path = _config.databasePath ??
        p.join(await factory.getDatabasesPath(), _config.databaseName);

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: DatabaseStrings.version,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch()
      ..execute(DatabaseStrings.logTableScript)
      ..execute(DatabaseStrings.createdAtIndexScript);
    await batch.commit(noResult: true);
  }

  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      const table = DatabaseStrings.logTable;
      final batch = db.batch()
        ..execute(
          "ALTER TABLE $table ADD COLUMN level TEXT NOT NULL DEFAULT 'info'",
        )
        ..execute('ALTER TABLE $table ADD COLUMN tag TEXT')
        ..execute('ALTER TABLE $table ADD COLUMN stackTrace TEXT')
        // Version 1 stored `DateTime.toString()` ("2024-05-01 13:45:10.123").
        // Convert it to ISO-8601 so dates sort and filter consistently.
        ..execute(
          "UPDATE $table SET createdAt = replace(createdAt, ' ', 'T') "
          "WHERE createdAt LIKE '____-__-__ %'",
        )
        ..execute(DatabaseStrings.createdAtIndexScript);
      await batch.commit(noResult: true);
    }
  }

  /// Returns the entries that match [filter], ordered by insertion.
  static Future<List<QzLogModel>> get({
    QzLogFilter? filter,
    int? limit,
    int? offset,
    bool newestFirst = false,
    int? afterId,
  }) async {
    final db = await database;
    final where = SqlWhere.fromFilter(filter, afterId: afterId);
    final rows = await db.query(
      DatabaseStrings.logTable,
      where: where.where,
      whereArgs: where.args,
      orderBy: newestFirst ? 'id DESC' : 'id ASC',
      // SQLite only accepts OFFSET together with LIMIT; -1 means "no limit".
      limit: limit ?? (offset != null && offset > 0 ? -1 : null),
      offset: offset != null && offset > 0 ? offset : null,
    );
    return rows.map(QzLogModel.fromJson).toList();
  }

  /// Number of entries that match [filter].
  static Future<int> count({QzLogFilter? filter}) async {
    final db = await database;
    final where = SqlWhere.fromFilter(filter);
    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM ${DatabaseStrings.logTable}'
      '${where.where == null ? '' : ' WHERE ${where.where}'}',
      where.args,
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Inserts [logModel] and returns its id.
  static Future<int> insert(QzLogModel logModel) async {
    final db = await database;
    final values = logModel.toJson()..remove('id');
    return db.insert(DatabaseStrings.logTable, values);
  }

  /// Deletes the entries that match [filter] and returns how many were
  /// removed. Without a filter every entry is removed.
  static Future<int> delete({QzLogFilter? filter}) async {
    final db = await database;
    final where = SqlWhere.fromFilter(filter);
    return db.delete(
      DatabaseStrings.logTable,
      where: where.where,
      whereArgs: where.args,
    );
  }

  /// Deletes every entry.
  static Future<void> deleteAll() async {
    await delete();
  }

  /// Applies the retention policy: keeps at most [maxEntries] entries and
  /// removes entries older than [maxAge]. Returns how many were removed.
  static Future<int> prune({int? maxEntries, Duration? maxAge}) async {
    if (maxEntries == null && maxAge == null) return 0;
    final db = await database;
    const table = DatabaseStrings.logTable;
    var removed = 0;
    if (maxAge != null) {
      removed += await db.delete(
        table,
        where: 'createdAt < ?',
        whereArgs: [formatTimestamp(DateTime.now().subtract(maxAge))],
      );
    }
    if (maxEntries != null) {
      removed += await db.rawDelete(
        'DELETE FROM $table WHERE id <= '
        '(SELECT id FROM $table ORDER BY id DESC LIMIT 1 OFFSET ?)',
        [maxEntries],
      );
    }
    return removed;
  }
}
