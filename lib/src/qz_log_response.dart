import 'dart:io';

import 'model/qz_log_config.dart';
import 'model/qz_log_export_format.dart';
import 'model/qz_log_filter.dart';
import 'model/qz_log_level.dart';
import 'model/qz_log_model.dart';
import 'repository/qz_log_repository.dart';

/// Entry point of the package: records logs in a local SQLite database and
/// exports them to files.
///
/// Every member is static, so there is nothing to instantiate:
///
/// ```dart
/// await QzLog.info('User signed in', tag: 'auth');
/// try {
///   ...
/// } catch (e, s) {
///   await QzLog.error('Payment failed', error: e, stackTrace: s);
/// }
/// final file = await QzLog.exportLogs(format: QzLogExportFormat.csv);
/// ```
///
/// Errors raised by the database or the file system are rethrown to the
/// caller.
class QzLog {
  QzLog._();

  /// The configuration currently in use.
  static QzLogConfig get config => QzLogRepository.config;

  /// Applies [config]. Call it once, usually before `runApp`. Calling it again
  /// closes the current database connection so the new settings take effect.
  static Future<void> configure(QzLogConfig config) =>
      QzLogRepository.configure(config);

  /// Closes the database connection. It is reopened automatically by the next
  /// operation.
  static Future<void> close() => QzLogRepository.close();

  /// Records a new entry.
  ///
  /// [log] is the message, [exception] an optional description of the related
  /// error, [level] its severity, [tag] an optional group name and
  /// [stackTrace] an optional stack trace.
  ///
  /// Entries below [QzLogConfig.minLevel] are ignored.
  static Future<void> insertLog({
    required String log,
    String? exception,
    QzLogLevel level = QzLogLevel.info,
    String? tag,
    StackTrace? stackTrace,
  }) async {
    await QzLogRepository.insertLog(
      log: log,
      exception: exception,
      level: level,
      tag: tag,
      stackTrace: stackTrace?.toString(),
    );
  }

  /// Records a [QzLogLevel.debug] entry.
  static Future<void> debug(String message, {String? tag}) =>
      insertLog(log: message, level: QzLogLevel.debug, tag: tag);

  /// Records a [QzLogLevel.info] entry.
  static Future<void> info(String message, {String? tag}) =>
      insertLog(log: message, tag: tag);

  /// Records a [QzLogLevel.warning] entry.
  static Future<void> warning(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    String? tag,
  }) =>
      insertLog(
        log: message,
        exception: error?.toString(),
        level: QzLogLevel.warning,
        tag: tag,
        stackTrace: stackTrace,
      );

  /// Records a [QzLogLevel.error] entry. [error] is stored as the exception.
  static Future<void> error(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    String? tag,
  }) =>
      insertLog(
        log: message,
        exception: error?.toString(),
        level: QzLogLevel.error,
        tag: tag,
        stackTrace: stackTrace,
      );

  /// Records a [QzLogLevel.fatal] entry. [error] is stored as the exception.
  static Future<void> fatal(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    String? tag,
  }) =>
      insertLog(
        log: message,
        exception: error?.toString(),
        level: QzLogLevel.fatal,
        tag: tag,
        stackTrace: stackTrace,
      );

  /// Returns every stored entry, oldest first.
  static Future<List<QzLogModel>> getAllLogs() => QzLogRepository.getAllLogs();

  /// Returns the entries that match [filter], oldest first unless
  /// [newestFirst] is `true`. Use [limit] and [offset] to paginate.
  static Future<List<QzLogModel>> getLogs({
    QzLogFilter? filter,
    int? limit,
    int? offset,
    bool newestFirst = false,
  }) =>
      QzLogRepository.getLogs(
        filter: filter,
        limit: limit,
        offset: offset,
        newestFirst: newestFirst,
      );

  /// Number of stored entries that match [filter] (all entries by default).
  static Future<int> countLogs({QzLogFilter? filter}) =>
      QzLogRepository.countLogs(filter: filter);

  /// Whether at least one entry is stored.
  static Future<bool> logExists() => QzLogRepository.logExists();

  /// Erases every entry from the database and every exported file.
  static Future<void> deleteAll() => QzLogRepository.deleteAll();

  /// Erases every entry from the database, keeping exported files.
  static Future<void> deleteLogFromDatabase() =>
      QzLogRepository.deleteLogFromDatabase();

  /// Erases the entries that match [filter] and returns how many were
  /// removed.
  static Future<int> deleteLogs({required QzLogFilter filter}) =>
      QzLogRepository.deleteLogs(filter: filter);

  /// Erases the entries older than [age] and returns how many were removed.
  static Future<int> deleteLogsOlderThan(Duration age) =>
      QzLogRepository.deleteLogs(
        filter: QzLogFilter(to: DateTime.now().subtract(age)),
      );

  /// Erases the export directory and every file in it. Pass [directory] to
  /// erase a directory used with `exportLogs(directory: ...)` instead.
  static Future<void> deleteAllFiles({Directory? directory}) =>
      QzLogRepository.deleteAllFiles(directory: directory);

  /// Exports the entries that match [filter] (all by default) to a file and
  /// returns it. Returns `null` when there is nothing to export.
  ///
  /// The file is written to [directory], or to [getExportDirectory] when it is
  /// omitted. [fileName] defaults to `QzLog_<yyyyMMdd_HHmmss>`; the extension
  /// of [format] is appended automatically. An existing file with the same
  /// name is overwritten.
  static Future<File?> exportLogs({
    QzLogExportFormat format = QzLogExportFormat.txt,
    QzLogFilter? filter,
    Directory? directory,
    String? fileName,
  }) =>
      QzLogRepository.exportLogs(
        format: format,
        filter: filter,
        directory: directory,
        fileName: fileName,
      );

  /// Returns the entries that match [filter] formatted as [format], for
  /// example to share them or send them to a server without writing a file.
  static Future<String> exportLogsAsString({
    QzLogExportFormat format = QzLogExportFormat.txt,
    QzLogFilter? filter,
  }) =>
      QzLogRepository.exportLogsAsString(format: format, filter: filter);

  /// Directory where [exportLogs] writes files by default. It may not exist
  /// until the first export.
  ///
  /// See [QzLogConfig.exportDirectory] for the default location.
  static Future<Directory> getExportDirectory() =>
      QzLogRepository.getExportDirectory();

  /// Files in the export directory (or [directory]), newest first.
  static Future<List<File>> getExportedFiles({Directory? directory}) =>
      QzLogRepository.getExportedFiles(directory: directory);

  /// Does nothing and completes immediately.
  ///
  /// Since version 2.0.0 exported files are written to an app-specific
  /// directory that needs no runtime permission, and the package no longer
  /// depends on `permission_handler`. If you export to a public directory
  /// with `exportLogs(directory: ...)`, request the permissions your app needs
  /// yourself.
  @Deprecated(
    'No longer needed: exports go to an app-specific directory that requires '
    'no permission. Will be removed in 3.0.0.',
  )
  static Future<void> checkAndRequestPermission() async {}
}
