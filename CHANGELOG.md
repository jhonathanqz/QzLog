## 2.0.1 - Documentation

- Complete README rewrite with examples and API reference.

## 2.0.0

**Breaking changes** (see "Migrating from 1.x" in the README):

- Exports are written to an app-specific directory (Android:
  `Android/data/<package>/files/QzLog`, other platforms: application
  documents directory) instead of the public `Download/QzLog` folder, so no
  storage permission is needed. Exporting on iOS no longer throws.
- Removed the `permission_handler` dependency. `checkAndRequestPermission()`
  is deprecated and is now a no-op.
- The TXT export now writes one readable line per entry; CSV and JSON are
  available through `QzLogExportFormat`.
- Default export file names are `QzLog_<yyyyMMdd_HHmmss>.<ext>`.
- `QzLogModel.exception` is `null` when no exception was logged (was `''`).
- Requires Dart 3.4 and Flutter 3.22 or newer.

**New features**

- Log levels (`QzLogLevel`), tags and stack traces, with the `debug`, `info`,
  `warning`, `error` and `fatal` shortcuts. `insertLog` gained the optional
  `level`, `tag` and `stackTrace` parameters.
- `QzLog.configure(QzLogConfig(...))`: minimum level, retention by number of
  entries (`maxEntries`) and age (`maxAge`), console output, database
  name/path/factory (desktop and tests via `sqflite_common_ffi`) and export
  directory.
- `getLogs` with `QzLogFilter` (level, tag, text search, date range),
  pagination and ordering; `countLogs`; `deleteLogs`; `deleteLogsOlderThan`.
- Export formats TXT, CSV and JSON; `exportLogs` accepts `format`, `filter`,
  `directory` and `fileName`. New `exportLogsAsString`, `getExportDirectory`
  and `getExportedFiles`. `deleteAllFiles` accepts a `directory`.
- `QzLog.close()` to release the database connection.
- `QzLogModel` is now exported from `package:qz_log/qz_log.dart`, is
  immutable (`const` constructor), implements `==`/`hashCode`/`toString`
  and has `level`, `tag`, `stackTrace` and `dateTime`.

**Fixes and improvements**

- Existing databases are migrated (schema version 2) without losing logs;
  `createdAt` is stored as ISO-8601 so it sorts and filters correctly.
- The database connection is opened only once even under concurrent calls.
- `logExists` no longer loads every row.
- Exports are streamed in pages instead of being built in memory, CSV values
  are escaped correctly, the empty first line is gone and file names no longer
  contain spaces or `:`.
- Removed the debug `print` of every path segment during export.
- Removed the `csv` dependency; updated `sqflite`, `path_provider`, `path`
  and `flutter_lints`.
- Added dartdoc comments to the whole public API, unit tests and a new
  example app.

## 1.0.5

- Update readme

## 1.0.4 - Fix License

- TODO: Fix license documentation

## 1.0.3 - Add License

- TODO: Insert license documentation

## 1.0.2 - Fix performance and documentation

- TODO: Configure static functions and detailed documentation.

## 1.0.1 - Fix performance

- TODO: Configure static functions.

## 1.0.0 - Initial release

- TODO: Add check permission and refactor external storage.

## 0.0.1 - Initial release

- TODO: Initial release to QzLog with Flutter.
