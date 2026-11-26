<h1 align="center">QzLog</h1>

<p align="center">
  <a href="https://pub.dev/packages/qz_log"><img src="https://img.shields.io/pub/v/qz_log.svg" alt="pub version"></a>
  <a href="https://github.com/jhonathanqz/QzLog/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT license"></a>
</p>

Record logs in a local SQLite database and export them to **TXT**, **CSV** or
**JSON** files. Useful to collect diagnostics on a device and send them to
support, attach them to bug reports or inspect them later.

<a href="https://buymeacoffee.com/jhonathanqr" target="_blank">
  <img src="https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png" alt="Buy Me A Coffee" height="41" width="174">
</a>

## Features

- Persist logs in SQLite (survives app restarts).
- Log levels (`debug`, `info`, `warning`, `error`, `fatal`), tags, exceptions
  and stack traces.
- Query with filters (level, tag, text search, date range) and pagination.
- Retention rules: keep at most N entries and/or drop entries older than a
  given age.
- Export to TXT, CSV (RFC 4180) or JSON, to a file or to a `String`. Exports
  are streamed in pages, so large databases don't need to fit in memory.
- No runtime permissions: files go to an app-specific directory by default.
- Optional echo to the debug console.

## Platform support

| Android | iOS | macOS | Windows / Linux | Web |
| :-----: | :-: | :---: | :-------------: | :-: |
|   ✅    | ✅  |  ✅   |  ✅ (see below)  | ❌  |

Windows and Linux need the FFI implementation of sqflite: add
[`sqflite_common_ffi`](https://pub.dev/packages/sqflite_common_ffi) to your app
and pass its factory to QzLog:

```dart
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

sqfliteFfiInit();
await QzLog.configure(QzLogConfig(databaseFactory: databaseFactoryFfi));
```

The web is not supported because the package writes files with `dart:io`.

## Installation

```sh
flutter pub add qz_log
```

```dart
import 'package:qz_log/qz_log.dart';
```

No extra platform setup is required.

## Usage

### Configure (optional)

Call `configure` once, for example in `main` before `runApp`. Every option has
a default, so this step can be skipped.

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await QzLog.configure(
    const QzLogConfig(
      minLevel: QzLogLevel.info,     // ignore debug entries
      maxEntries: 5000,              // keep only the newest 5000 entries
      maxAge: Duration(days: 30),    // drop entries older than 30 days
      printToConsole: true,          // also print to the debug console
    ),
  );
  runApp(const MyApp());
}
```

### Record logs

```dart
await QzLog.info('User signed in', tag: 'auth');
await QzLog.debug('Response: $body', tag: 'network');
await QzLog.warning('Slow response', tag: 'network');

try {
  await pay();
} catch (e, s) {
  await QzLog.error('Payment failed', error: e, stackTrace: s, tag: 'payment');
}

// The original API still works (level defaults to info):
await QzLog.insertLog(log: 'Test Log', exception: 'Function insert');
await QzLog.insertLog(log: 'Disk full', level: QzLogLevel.fatal);
```

### Read logs

```dart
final all = await QzLog.getAllLogs();             // oldest first
final exists = await QzLog.logExists();
final total = await QzLog.countLogs();

final recentErrors = await QzLog.getLogs(
  filter: QzLogFilter(
    minLevel: QzLogLevel.error,
    from: DateTime.now().subtract(const Duration(days: 1)),
  ),
  newestFirst: true,
  limit: 50,
);

for (final entry in recentErrors) {
  print('${entry.dateTime} ${entry.level.label} ${entry.log} ${entry.exception}');
}
```

`QzLogFilter` accepts `minLevel`, `levels`, `tag`, `search` (matches the
message or the exception), `from` (inclusive) and `to` (exclusive).

### Export

```dart
// TXT file in the default export directory. Returns null if there are no logs.
final File? file = await QzLog.exportLogs();

// CSV with only warnings and errors, custom name and directory.
final csv = await QzLog.exportLogs(
  format: QzLogExportFormat.csv,
  filter: const QzLogFilter(minLevel: QzLogLevel.warning),
  fileName: 'support_report',             // -> support_report.csv
  directory: Directory('/some/other/dir'), // optional
);

// JSON as a String (e.g. to upload it or share it).
final json = await QzLog.exportLogsAsString(format: QzLogExportFormat.json);

// Where files go, and which files exist.
final dir = await QzLog.getExportDirectory();
final files = await QzLog.getExportedFiles();
```

Default export directory (`<base>/QzLog`):

- **Android:** app-specific external storage,
  `Android/data/<your.package>/files/QzLog`. Reachable over USB or with a file
  manager, and no permission is needed.
- **iOS / macOS / others:** the application documents directory. On iOS, add
  `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` to
  `Info.plist` if you want the files to show up in the Files app.

Use `QzLogConfig(exportDirectory: ...)` or the `directory` argument to write
somewhere else. To share an exported file, combine it with a package such as
[`share_plus`](https://pub.dev/packages/share_plus).

Example TXT output:

```text
2024-05-01T13:45:10.123 [INFO] [auth] User signed in
2024-05-01T13:45:12.456 [ERROR] [payment] Payment failed
  Exception: SocketException: Connection refused
  StackTrace:
    #0      pay (package:app/payment.dart:10:5)
    ...
```

### Delete

```dart
await QzLog.deleteLogs(filter: const QzLogFilter(tag: 'network')); // matching entries
await QzLog.deleteLogsOlderThan(const Duration(days: 7));
await QzLog.deleteLogFromDatabase(); // every entry, keeps exported files
await QzLog.deleteAllFiles();        // exported files only
await QzLog.deleteAll();             // entries and exported files
```

### Testing

In unit tests, use the FFI factory and a temporary (or in-memory) database:

```dart
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

setUp(() async {
  sqfliteFfiInit();
  await QzLog.configure(
    QzLogConfig(
      databaseFactory: databaseFactoryFfiNoIsolate,
      databasePath: inMemoryDatabasePath,
      exportDirectory: Directory.systemTemp.createTempSync(),
    ),
  );
});

tearDown(QzLog.close);
```

## Migrating from 1.x

Version 2.0.0 keeps the 1.x methods, but a few things changed:

- **Exports are written to an app-specific directory** instead of the public
  `Download/QzLog` folder (see [Export](#export)). Writing to public storage
  required `MANAGE_EXTERNAL_STORAGE`, which Google Play restricts, and broke
  on iOS. If you need another location, pass `directory:` to `exportLogs`
  and handle any permission yourself.
- **`permission_handler` is no longer a dependency.**
  `QzLog.checkAndRequestPermission()` is deprecated and does nothing. You can
  remove it, and remove the storage permissions and
  `android:requestLegacyExternalStorage` from your `AndroidManifest.xml` if
  you only added them for QzLog.
- **The default TXT format changed** to one readable line per entry
  (`<date> [LEVEL] [tag] message`). 1.x wrote CSV-quoted rows to a `.txt`
  file; use `QzLogExportFormat.csv` for real CSV.
- **Default file names** are now `QzLog_<yyyyMMdd_HHmmss>.<ext>`. The 1.x
  name used the date of the last entry and contained characters that are
  invalid on some file systems.
- **`QzLogModel.exception` stays `null`** when no exception was logged
  (1.x returned an empty string). `QzLogModel` is now exported by
  `package:qz_log/qz_log.dart`, and has new `level`, `tag`, `stackTrace` and
  `dateTime` members.
- **`createdAt` is stored as ISO-8601** (`2024-05-01T13:45:10.123`). Existing
  databases are migrated automatically on first open and keep their logs.
- `deleteAllFiles()` deletes the new export directory. Files exported by 1.x
  to `Download/QzLog` are not touched.
- Requires Dart 3.4 / Flutter 3.22 or newer.

## Example

See the [example](https://github.com/jhonathanqz/QzLog/tree/main/example) app.

## License

MIT. Made by [Jhonathan Queiroz](https://github.com/jhonathanqz).
