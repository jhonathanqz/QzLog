import 'dart:developer' as developer;
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/helper/database_helper.dart';
import '../export/log_formatter.dart';
import '../model/qz_log_config.dart';
import '../model/qz_log_export_format.dart';
import '../model/qz_log_filter.dart';
import '../model/qz_log_level.dart';
import '../model/qz_log_model.dart';

/// Implements the operations exposed by `QzLog`.
class QzLogRepository {
  QzLogRepository._();

  /// Number of rows read from the database at a time while exporting.
  static const exportPageSize = 500;

  /// Current configuration.
  static QzLogConfig get config => DatabaseHelper.config;

  /// Replaces the configuration.
  static Future<void> configure(QzLogConfig config) =>
      DatabaseHelper.configure(config);

  /// Closes the database connection.
  static Future<void> close() => DatabaseHelper.close();

  /// Returns every stored entry, oldest first.
  static Future<List<QzLogModel>> getAllLogs() => DatabaseHelper.get();

  /// Returns the entries that match [filter].
  static Future<List<QzLogModel>> getLogs({
    QzLogFilter? filter,
    int? limit,
    int? offset,
    bool newestFirst = false,
  }) async {
    if (limit != null && limit < 0) {
      throw ArgumentError.value(limit, 'limit', 'must not be negative');
    }
    if (offset != null && offset < 0) {
      throw ArgumentError.value(offset, 'offset', 'must not be negative');
    }
    return DatabaseHelper.get(
      filter: filter,
      limit: limit,
      offset: offset,
      newestFirst: newestFirst,
    );
  }

  /// Number of entries that match [filter].
  static Future<int> countLogs({QzLogFilter? filter}) =>
      DatabaseHelper.count(filter: filter);

  /// Stores a new entry, unless [level] is below the configured minimum.
  ///
  /// Returns the id of the new entry, or `null` when it was ignored.
  static Future<int?> insertLog({
    required String log,
    String? exception,
    QzLogLevel level = QzLogLevel.info,
    String? tag,
    String? stackTrace,
  }) async {
    final config = DatabaseHelper.config;
    if (level < config.minLevel) return null;

    final model = QzLogModel(
      createdAt: formatTimestamp(DateTime.now()),
      log: log,
      exception: exception,
      level: level,
      tag: tag,
      stackTrace: stackTrace,
    );

    if (config.printToConsole) {
      developer.log(
        log,
        name: tag == null || tag.isEmpty ? 'QzLog' : 'QzLog/$tag',
        level: level.value,
        error: exception,
        stackTrace:
            stackTrace == null ? null : StackTrace.fromString(stackTrace),
      );
    }

    final id = await DatabaseHelper.insert(model);
    await DatabaseHelper.prune(
      maxEntries: config.maxEntries,
      maxAge: config.maxAge,
    );
    return id;
  }

  /// Erases every entry from the database and every exported file.
  static Future<void> deleteAll() async {
    await deleteLogFromDatabase();
    await deleteAllFiles();
  }

  /// Erases the export directory (or [directory]) with all its files.
  static Future<void> deleteAllFiles({Directory? directory}) async {
    final target = directory ?? await getExportDirectory();
    if (await target.exists()) {
      await target.delete(recursive: true);
    }
  }

  /// Erases every entry from the database.
  static Future<void> deleteLogFromDatabase() => DatabaseHelper.deleteAll();

  /// Erases the entries that match [filter] and returns how many were removed.
  static Future<int> deleteLogs({QzLogFilter? filter}) =>
      DatabaseHelper.delete(filter: filter);

  /// Whether at least one entry is stored.
  static Future<bool> logExists() async =>
      (await DatabaseHelper.get(limit: 1)).isNotEmpty;

  /// Directory that receives exported files (it may not exist yet).
  static Future<Directory> getExportDirectory() async {
    final config = DatabaseHelper.config;
    final custom = config.exportDirectory;
    if (custom != null) return custom;

    Directory? base;
    if (Platform.isAndroid) {
      base = await getExternalStorageDirectory();
    }
    base ??= await getApplicationDocumentsDirectory();
    return Directory(p.join(base.path, config.exportFolderName));
  }

  /// Lists the files in the export directory (or [directory]), newest first.
  static Future<List<File>> getExportedFiles({Directory? directory}) async {
    final target = directory ?? await getExportDirectory();
    if (!await target.exists()) return <File>[];
    final files =
        await target.list().where((e) => e is File).cast<File>().toList();
    final modified = <File, DateTime>{
      for (final file in files) file: await file.lastModified(),
    };
    files.sort((a, b) => modified[b]!.compareTo(modified[a]!));
    return files;
  }

  /// Writes the entries that match [filter] to a file and returns it, or
  /// returns `null` when there is nothing to export.
  static Future<File?> exportLogs({
    QzLogExportFormat format = QzLogExportFormat.txt,
    QzLogFilter? filter,
    Directory? directory,
    String? fileName,
  }) async {
    if (await DatabaseHelper.count(filter: filter) == 0) return null;

    final target = directory ?? await getExportDirectory();
    await target.create(recursive: true);
    final file = File(p.join(target.path, buildFileName(format, fileName)));

    final sink = file.openWrite();
    try {
      await _write(sink, format, filter, onPage: sink.flush);
      await sink.flush();
    } finally {
      await sink.close();
    }
    return file;
  }

  /// Returns the entries that match [filter] formatted as [format].
  static Future<String> exportLogsAsString({
    QzLogExportFormat format = QzLogExportFormat.txt,
    QzLogFilter? filter,
  }) async {
    final buffer = StringBuffer();
    await _write(buffer, format, filter);
    return buffer.toString();
  }

  static Future<void> _write(
    StringSink sink,
    QzLogExportFormat format,
    QzLogFilter? filter, {
    Future<void> Function()? onPage,
  }) async {
    final formatter = LogFormatter(format)..writeHeader(sink);
    int? lastId;
    while (true) {
      final page = await DatabaseHelper.get(
        filter: filter,
        limit: exportPageSize,
        afterId: lastId,
      );
      for (final entry in page) {
        formatter.writeEntry(sink, entry);
      }
      if (page.length < exportPageSize) break;
      lastId = page.last.id;
      await onPage?.call();
    }
    formatter.writeFooter(sink);
  }

  /// Builds a safe file name for an export.
  ///
  /// When [fileName] is `null` a name such as `QzLog_20240501_134510.txt` is
  /// generated. Otherwise characters that are invalid in file names are
  /// replaced by `_` and the extension of [format] is appended if missing.
  static String buildFileName(QzLogExportFormat format, [String? fileName]) {
    final extension = '.${format.extension}';
    var name = fileName?.trim() ?? '';
    if (name.isEmpty) {
      final now = DateTime.now();
      String two(int value) => value.toString().padLeft(2, '0');
      name = 'QzLog_${now.year}${two(now.month)}${two(now.day)}_'
          '${two(now.hour)}${two(now.minute)}${two(now.second)}';
    }
    name = name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_');
    if (name == '.' || name == '..') name = 'QzLog';
    if (!name.toLowerCase().endsWith(extension)) name += extension;
    return name;
  }
}
