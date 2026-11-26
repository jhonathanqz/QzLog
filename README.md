<h1 align="center">QzLog</h1>

<p align="center">
  <strong>Persistent, queryable and exportable logs for Flutter apps, stored in a local SQLite database.</strong>
</p>

<p align="center">
  <a href="https://pub.dev/packages/qz_log"><img src="https://img.shields.io/pub/v/qz_log.svg" alt="pub version"></a>
  <a href="https://pub.dev/packages/qz_log/score"><img src="https://img.shields.io/pub/likes/qz_log" alt="pub likes"></a>
  <a href="https://pub.dev/packages/qz_log/score"><img src="https://img.shields.io/pub/points/qz_log" alt="pub points"></a>
  <a href="https://github.com/jhonathanqz/QzLog/blob/main/LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT license"></a>
  <a href="#platform-support"><img src="https://img.shields.io/badge/platform-android%20%7C%20ios%20%7C%20macos%20%7C%20windows%20%7C%20linux-lightgrey.svg" alt="platforms"></a>
</p>

QzLog records log entries (with level, tag, exception and stack trace) in a
local SQLite database on the device, so they survive app restarts. You can
query and filter them, keep the database small with retention rules, show
them in an in-app viewer and export them to **TXT**, **CSV** or **JSON**
files. It is designed for the moment a user says "it crashed yesterday":
collect diagnostics on the device and send them to support, attach them to a
bug report or inspect them later. All the API is static, there is nothing to
instantiate and no runtime permission to request.

## Features

- **Persistent**: logs are stored in SQLite and survive app restarts.
- **Levels and tags**: `debug`, `info`, `warning`, `error`, `fatal`, plus an
  optional tag to group entries by feature.
- **Exceptions and stack traces**: store the error and its `StackTrace` next
  to the message.
- **Queries**: filter by minimum level, set of levels, tag, text search and
  date range, with pagination and ordering. Count and delete with the same
  filters.
- **Retention**: keep at most N entries and/or drop entries older than a
  given age, applied automatically on every insert.
- **Export**: TXT (human readable), CSV (RFC 4180) or JSON, to a file or to a
  `String`. Exports are streamed in pages, so large databases don't need to
  fit in memory.
- **No permissions**: files go to an app-specific directory by default.
- **Console echo**: optionally print every entry to the debug console via
  `dart:developer`.
- **Desktop and tests**: plug in `sqflite_common_ffi` for Windows, Linux and
  unit tests.

## Table of contents

- [Platform support](#platform-support)
- [Installation](#installation)
- [Platform setup](#platform-setup)
- [Quick start](#quick-start)
- [Usage examples](#usage-examples)
  - [Configure at app start](#configure-at-app-start)
  - [Log with levels and tags](#log-with-levels-and-tags)
  - [Log caught exceptions and uncaught errors](#log-caught-exceptions-and-uncaught-errors)
  - [Query with filters and pagination](#query-with-filters-and-pagination)
  - [Build a simple in-app log viewer](#build-a-simple-in-app-log-viewer)
  - [Export to TXT, CSV or JSON and share the file](#export-to-txt-csv-or-json-and-share-the-file)
  - [Retention and cleanup](#retention-and-cleanup)
  - [Unit testing with sqflite_common_ffi](#unit-testing-with-sqflite_common_ffi)
- [API reference](#api-reference)
- [Export file formats](#export-file-formats)
- [FAQ / Troubleshooting](#faq--troubleshooting)
- [Migrating from 1.x](#migrating-from-1x)
- [Contributing](#contributing)
- [License](#license)

## Platform support

| Platform | Supported | Notes |
| :------- | :-------: | :---- |
| Android  | ✅ | Works out of the box. |
| iOS      | ✅ | Works out of the box. |
| macOS    | ✅ | Works out of the box. |
| Windows  | ✅ | Requires `sqflite_common_ffi` ([setup](#windows-and-linux-ffi)). |
| Linux    | ✅ | Requires `sqflite_common_ffi` and the SQLite library ([setup](#windows-and-linux-ffi)). |
| Web      | ❌ | Not supported: the package writes files with `dart:io`. |

## Installation

```sh
flutter pub add qz_log
```

or add it to `pubspec.yaml` manually:

```yaml
dependencies:
  qz_log: ^2.0.1
```

Then import it:

```dart
import 'package:qz_log/qz_log.dart';
```

Requirements: Dart 3.4 / Flutter 3.22 or newer.

## Platform setup

### Android

No setup and no permission is needed. Exported files are written to the
app-specific external storage directory,
`Android/data/<your.package>/files/QzLog`, which can be reached over USB or
with a file manager. If that storage is not available, the application
documents directory is used instead. The files are removed when the app is
uninstalled.

### iOS

No setup is needed. Exported files are written to
`<Application Documents>/QzLog`. If you want them to show up in the **Files**
app, add these keys to `ios/Runner/Info.plist`:

```xml
<key>UIFileSharingEnabled</key>
<true/>
<key>LSSupportsOpeningDocumentsInPlace</key>
<true/>
```

### macOS

No setup is needed. With the App Sandbox enabled (the default), the
application documents directory lives inside the app container
(`~/Library/Containers/<bundle id>/Data/Documents/QzLog`). Writing to a
directory outside the container with `exportDirectory` or
`exportLogs(directory: ...)` requires the matching sandbox entitlements.

### Windows and Linux (FFI)

The default `sqflite` plugin does not run on Windows and Linux. Add
[`sqflite_common_ffi`](https://pub.dev/packages/sqflite_common_ffi) to your
app and pass its factory to QzLog:

```sh
flutter pub add sqflite_common_ffi
```

```dart
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:qz_log/qz_log.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    await QzLog.configure(QzLogConfig(databaseFactory: databaseFactoryFfi));
  }

  runApp(const MyApp());
}
```

- **Linux** needs the SQLite shared library, for example
  `sudo apt-get install libsqlite3-0 libsqlite3-dev` on Debian/Ubuntu.
- **Windows**: if `sqlite3.dll` cannot be found at runtime, follow the
  [`sqflite_common_ffi` instructions](https://pub.dev/packages/sqflite_common_ffi)
  to bundle it with your app.

## Quick start

```dart
import 'package:qz_log/qz_log.dart';

Future<void> example() async {
  await QzLog.info('App started');
  await QzLog.error('Request failed', error: Exception('timeout'), tag: 'api');
  final logs = await QzLog.getAllLogs();
  final file = await QzLog.exportLogs(); // TXT file, or null when empty
}
```

That's it: no configuration is required, every option has a default.

## Usage examples

### Configure at app start

Call `QzLog.configure` once, before `runApp`. Calling it again closes the
current database connection so the new settings take effect.

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:qz_log/qz_log.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await QzLog.configure(
    QzLogConfig(
      // Keep debug entries only in debug builds.
      minLevel: kReleaseMode ? QzLogLevel.info : QzLogLevel.debug,
      maxEntries: 5000,                 // keep only the newest 5000 entries
      maxAge: const Duration(days: 30), // drop entries older than 30 days
      printToConsole: kDebugMode,       // also print to the debug console
      databaseName: 'app_logs.db',      // default: qz_log.db
      exportFolderName: 'Diagnostics',  // default: QzLog
    ),
  );

  await QzLog.info('App started', tag: 'lifecycle');
  runApp(const MyApp());
}
```

You can read the active configuration at any time with `QzLog.config`, and
derive a new one with `copyWith`:

```dart
await QzLog.configure(QzLog.config.copyWith(minLevel: QzLogLevel.warning));
```

### Log with levels and tags

Each level has a shortcut. `debug` and `info` take a message and an optional
tag; `warning`, `error` and `fatal` also accept an `error` and a
`stackTrace`.

```dart
await QzLog.debug('GET /orders -> 200 (125 ms)', tag: 'network');
await QzLog.info('User signed in', tag: 'auth');
await QzLog.warning('Cache miss, falling back to network', tag: 'cache');
await QzLog.error('Could not load orders', tag: 'orders');
await QzLog.fatal('Database corrupted', tag: 'storage');
```

`insertLog` is the general form (and the 1.x API). `level` defaults to
`QzLogLevel.info`, and `exception` is a free-form `String`:

```dart
await QzLog.insertLog(log: 'Test Log', exception: 'Function insert');
await QzLog.insertLog(
  log: 'Disk almost full',
  level: QzLogLevel.warning,
  tag: 'storage',
);
```

Entries below `QzLogConfig.minLevel` are silently ignored (neither stored nor
printed). Levels are comparable, which is handy for your own checks:

```dart
if (QzLogLevel.error >= QzLog.config.minLevel) {
  // error entries will be stored
}
```

A small wrapper keeps the tag in one place:

```dart
class OrdersRepository {
  static const _tag = 'orders';

  Future<void> sync() async {
    await QzLog.info('Sync started', tag: _tag);
    // ...
    await QzLog.info('Sync finished', tag: _tag);
  }
}
```

### Log caught exceptions and uncaught errors

Pass the caught error and stack trace to `error` (or `warning` / `fatal`).
The error is stored as `exception` (via `toString()`) and the stack trace as
`stackTrace`:

```dart
Future<void> pay(Order order) async {
  try {
    await paymentService.charge(order);
  } on TimeoutException catch (e, s) {
    await QzLog.warning('Payment timed out, retrying',
        error: e, stackTrace: s, tag: 'payment');
  } catch (e, s) {
    await QzLog.error('Payment failed for order ${order.id}',
        error: e, stackTrace: s, tag: 'payment');
    rethrow;
  }
}
```

To capture errors you did not catch, hook QzLog into Flutter's global
handlers in `main()`. `FlutterError.onError` receives errors thrown by the
framework (build, layout, paint), and `PlatformDispatcher.instance.onError`
receives uncaught asynchronous errors:

```dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qz_log/qz_log.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await QzLog.configure(const QzLogConfig(maxEntries: 5000));

  // Errors thrown inside the Flutter framework.
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details); // keep the default console output
    unawaited(QzLog.fatal(
      details.exceptionAsString(),
      error: details.exception,
      stackTrace: details.stack,
      tag: 'flutter',
    ));
  };

  // Uncaught asynchronous errors.
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    unawaited(QzLog.fatal(
      'Uncaught error',
      error: error,
      stackTrace: stack,
      tag: 'platform',
    ));
    return true; // the error was handled
  };

  runApp(const MyApp());
}
```

The handlers are synchronous, so the `Future` returned by QzLog is not
awaited (`unawaited` from `dart:async` makes that explicit). If you also use
a crash reporting service, call it from the same handlers.

### Query with filters and pagination

```dart
final all = await QzLog.getAllLogs(); // every entry, oldest first
final hasLogs = await QzLog.logExists();
final total = await QzLog.countLogs();

// Errors and fatal entries from the last 24 hours, newest first.
final recentErrors = await QzLog.getLogs(
  filter: QzLogFilter(
    minLevel: QzLogLevel.error,
    from: DateTime.now().subtract(const Duration(hours: 24)),
  ),
  newestFirst: true,
  limit: 50,
);

for (final entry in recentErrors) {
  print('${entry.dateTime} ${entry.level.label} [${entry.tag}] ${entry.log}');
  if (entry.exception != null) print('  ${entry.exception}');
}
```

Filter criteria are combined with AND, and every one of them is optional:

```dart
// Only warnings from the "network" tag that mention "timeout"
// (in the message or the exception, case-insensitive).
const networkTimeouts = QzLogFilter(
  levels: {QzLogLevel.warning},
  tag: 'network',
  search: 'timeout',
);

// Everything logged yesterday: `from` is inclusive, `to` is exclusive.
final today = DateTime.now();
final midnight = DateTime(today.year, today.month, today.day);
final yesterday = QzLogFilter(
  from: midnight.subtract(const Duration(days: 1)),
  to: midnight,
);

final count = await QzLog.countLogs(filter: networkTimeouts);
final entries = await QzLog.getLogs(filter: yesterday);
```

Paginate with `limit` and `offset`:

```dart
const pageSize = 100;

Future<List<QzLogModel>> loadPage(int page) => QzLog.getLogs(
      filter: const QzLogFilter(minLevel: QzLogLevel.info),
      newestFirst: true,
      limit: pageSize,
      offset: page * pageSize,
    );

final firstPage = await loadPage(0);
final secondPage = await loadPage(1);
```

### Build a simple in-app log viewer

A screen that lists the newest entries, filters them by level, shows the
exception and stack trace on tap, and loads more entries on demand. Handy as
a hidden "developer options" page.

```dart
import 'package:flutter/material.dart';
import 'package:qz_log/qz_log.dart';

class LogViewerPage extends StatefulWidget {
  const LogViewerPage({super.key});

  @override
  State<LogViewerPage> createState() => _LogViewerPageState();
}

class _LogViewerPageState extends State<LogViewerPage> {
  static const _pageSize = 50;

  final _entries = <QzLogModel>[];
  QzLogLevel _minLevel = QzLogLevel.debug;
  bool _loading = false;
  bool _hasMore = true;

  QzLogFilter get _filter => QzLogFilter(minLevel: _minLevel);

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    _entries.clear();
    _hasMore = true;
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    _loading = true; // the list already shows a spinner as its last item
    final page = await QzLog.getLogs(
      filter: _filter,
      newestFirst: true,
      limit: _pageSize,
      offset: _entries.length,
    );
    if (!mounted) return;
    setState(() {
      _entries.addAll(page);
      _hasMore = page.length == _pageSize;
      _loading = false;
    });
  }

  Future<void> _clear() async {
    await QzLog.deleteLogFromDatabase();
    await _reload();
  }

  Color _color(QzLogLevel level) => switch (level) {
        QzLogLevel.debug => Colors.grey,
        QzLogLevel.info => Colors.blue,
        QzLogLevel.warning => Colors.orange,
        QzLogLevel.error => Colors.red,
        QzLogLevel.fatal => Colors.purple,
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Logs'),
        actions: [
          PopupMenuButton<QzLogLevel>(
            icon: const Icon(Icons.filter_list),
            initialValue: _minLevel,
            onSelected: (level) {
              _minLevel = level;
              _reload();
            },
            itemBuilder: (_) => [
              for (final level in QzLogLevel.values)
                PopupMenuItem(value: level, child: Text('${level.label}+')),
            ],
          ),
          IconButton(icon: const Icon(Icons.delete), onPressed: _clear),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView.builder(
          itemCount: _entries.length + (_hasMore ? 1 : 0),
          itemBuilder: (context, index) {
            if (index == _entries.length) {
              _loadMore();
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final entry = _entries[index];
            final details = [entry.exception, entry.stackTrace]
                .whereType<String>()
                .join('\n\n');
            return ExpansionTile(
              leading: Icon(Icons.circle, size: 12, color: _color(entry.level)),
              title: Text(entry.log ?? ''),
              subtitle: Text(
                '${entry.createdAt ?? ''}  ${entry.tag ?? ''}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              children: [
                if (details.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      details,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
```

### Export to TXT, CSV or JSON and share the file

`exportLogs` writes the entries that match an optional filter to a file and
returns it, or returns `null` when there is nothing to export. The extension
is added automatically and an existing file with the same name is
overwritten.

```dart
import 'dart:io';

// TXT file in the default export directory, named QzLog_<yyyyMMdd_HHmmss>.txt.
final File? txt = await QzLog.exportLogs();

// CSV with only warnings and above, with a custom file name.
final File? csv = await QzLog.exportLogs(
  format: QzLogExportFormat.csv,
  filter: const QzLogFilter(minLevel: QzLogLevel.warning),
  fileName: 'support_report', // -> support_report.csv
);

// JSON of the last 7 days, written to a directory of your choice.
final File? json = await QzLog.exportLogs(
  format: QzLogExportFormat.json,
  filter: QzLogFilter(
    from: DateTime.now().subtract(const Duration(days: 7)),
  ),
  directory: Directory.systemTemp,
);

// Where files go by default, and which files were exported (newest first).
final Directory dir = await QzLog.getExportDirectory();
final List<File> files = await QzLog.getExportedFiles();
```

Without writing a file, for example to upload the logs to your backend:

```dart
final String body = await QzLog.exportLogsAsString(
  format: QzLogExportFormat.json,
  filter: const QzLogFilter(minLevel: QzLogLevel.error),
);
// await http.post(uri, body: body, headers: {'content-type': 'application/json'});
```

**Sharing the file.** QzLog does not depend on any sharing package. To open
the platform share sheet (email, chat apps, Drive...), add
[`share_plus`](https://pub.dev/packages/share_plus) to **your app**
(`flutter pub add share_plus`) and pass it the exported file. Example with
the `share_plus` 11+ API:

```dart
import 'package:qz_log/qz_log.dart';
import 'package:share_plus/share_plus.dart';

Future<void> shareLogs() async {
  final file = await QzLog.exportLogs(format: QzLogExportFormat.txt);
  if (file == null) return; // nothing logged yet

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      subject: 'App logs',
      text: 'Logs exported from the app',
    ),
  );
}
```

`share_plus` is only an example: it is an external package and is **not** a
dependency of `qz_log`.

### Retention and cleanup

Automatic retention is configured once and runs after every insert:

```dart
await QzLog.configure(
  const QzLogConfig(
    maxEntries: 10000,          // remove the oldest entries above 10 000
    maxAge: Duration(days: 14), // remove entries older than 14 days
  ),
);
```

Manual cleanup:

```dart
// Entries that match a filter; returns how many were removed.
final int removed =
    await QzLog.deleteLogs(filter: const QzLogFilter(tag: 'network'));

// Entries older than a given age; returns how many were removed.
final int old = await QzLog.deleteLogsOlderThan(const Duration(days: 7));

await QzLog.deleteLogFromDatabase(); // every entry, keeps exported files
await QzLog.deleteAllFiles();        // the export directory and its files
await QzLog.deleteAll();             // every entry and every exported file

// Exported to a custom directory? Delete it explicitly.
await QzLog.deleteAllFiles(directory: Directory.systemTemp);
```

A common pattern is to remove old exported files after they were shared:

```dart
final files = await QzLog.getExportedFiles(); // newest first
for (final file in files.skip(3)) {
  await file.delete(); // keep the 3 most recent exports
}
```

Call `QzLog.close()` to release the database connection (for example in
tests). It is reopened automatically by the next operation.

> Note: `deleteAllFiles` deletes the **whole** target directory. Don't point
> it (or `exportDirectory`) at a directory that contains other files you
> want to keep.

### Unit testing with sqflite_common_ffi

`sqflite` needs a device, so in unit tests use the FFI factory with an
in-memory (or temporary) database and a temporary export directory. Add the
dev dependency:

```sh
flutter pub add --dev sqflite_common_ffi
```

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:qz_log/qz_log.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory exportDir;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    exportDir = await Directory.systemTemp.createTemp('qz_log_test_');
    await QzLog.configure(
      QzLogConfig(
        databaseFactory: databaseFactoryFfiNoIsolate,
        databasePath: inMemoryDatabasePath,
        exportDirectory: exportDir,
      ),
    );
  });

  tearDown(() async {
    await QzLog.close(); // an in-memory database is discarded on close
    await exportDir.delete(recursive: true);
  });

  test('stores errors with their stack trace', () async {
    try {
      throw StateError('boom');
    } catch (e, s) {
      await QzLog.error('Something failed', error: e, stackTrace: s);
    }

    final logs = await QzLog.getLogs(
      filter: const QzLogFilter(minLevel: QzLogLevel.error),
    );
    expect(logs, hasLength(1));
    expect(logs.single.exception, contains('boom'));
    expect(logs.single.stackTrace, isNotNull);
  });

  test('exports a CSV file', () async {
    await QzLog.info('hello', tag: 'test');

    final file = await QzLog.exportLogs(format: QzLogExportFormat.csv);
    expect(file, isNotNull);
    expect(await file!.readAsString(), contains('hello'));
  });
}
```

## API reference

All members of `QzLog` are static.

### `QzLog`

| Member | Returns | Description |
| :----- | :------ | :---------- |
| `config` | `QzLogConfig` | The configuration currently in use (getter). |
| `configure(QzLogConfig config)` | `Future<void>` | Applies a configuration. Closes the current connection so the new settings take effect. |
| `close()` | `Future<void>` | Closes the database connection; reopened by the next operation. |
| `insertLog({required String log, String? exception, QzLogLevel level = QzLogLevel.info, String? tag, StackTrace? stackTrace})` | `Future<void>` | Records an entry. Ignored when `level` is below `minLevel`. |
| `debug(String message, {String? tag})` | `Future<void>` | Records a `debug` entry. |
| `info(String message, {String? tag})` | `Future<void>` | Records an `info` entry. |
| `warning(String message, {Object? error, StackTrace? stackTrace, String? tag})` | `Future<void>` | Records a `warning` entry; `error.toString()` is stored as the exception. |
| `error(String message, {Object? error, StackTrace? stackTrace, String? tag})` | `Future<void>` | Records an `error` entry. |
| `fatal(String message, {Object? error, StackTrace? stackTrace, String? tag})` | `Future<void>` | Records a `fatal` entry. |
| `getAllLogs()` | `Future<List<QzLogModel>>` | Every entry, oldest first. |
| `getLogs({QzLogFilter? filter, int? limit, int? offset, bool newestFirst = false})` | `Future<List<QzLogModel>>` | Entries matching `filter`, with pagination and ordering. Throws `ArgumentError` for a negative `limit` or `offset`. |
| `countLogs({QzLogFilter? filter})` | `Future<int>` | Number of entries matching `filter` (all by default). |
| `logExists()` | `Future<bool>` | Whether at least one entry is stored. |
| `deleteLogs({required QzLogFilter filter})` | `Future<int>` | Deletes matching entries; returns how many were removed. |
| `deleteLogsOlderThan(Duration age)` | `Future<int>` | Deletes entries older than `age`; returns how many were removed. |
| `deleteLogFromDatabase()` | `Future<void>` | Deletes every entry, keeps exported files. |
| `deleteAllFiles({Directory? directory})` | `Future<void>` | Deletes the export directory (or `directory`) with all its files. |
| `deleteAll()` | `Future<void>` | Deletes every entry and the default export directory. |
| `exportLogs({QzLogExportFormat format = QzLogExportFormat.txt, QzLogFilter? filter, Directory? directory, String? fileName})` | `Future<File?>` | Writes matching entries to a file; `null` when nothing matches. |
| `exportLogsAsString({QzLogExportFormat format = QzLogExportFormat.txt, QzLogFilter? filter})` | `Future<String>` | Matching entries formatted as `format`. |
| `getExportDirectory()` | `Future<Directory>` | Default export directory (may not exist until the first export). |
| `getExportedFiles({Directory? directory})` | `Future<List<File>>` | Files in the export directory (or `directory`), newest first. |
| `checkAndRequestPermission()` | `Future<void>` | **Deprecated**, no-op. Will be removed in 3.0.0. |

Errors raised by the database or the file system are rethrown to the caller.

### `QzLogConfig`

All fields are optional. Use `copyWith` to derive a configuration.

| Field | Type | Default | Description |
| :---- | :--- | :------ | :---------- |
| `minLevel` | `QzLogLevel` | `QzLogLevel.debug` | Entries less severe than this are ignored (not stored nor printed). |
| `maxEntries` | `int?` | `null` (unlimited) | Maximum number of entries kept; the oldest are removed. Must be greater than zero. |
| `maxAge` | `Duration?` | `null` (forever) | Entries older than this are removed. |
| `printToConsole` | `bool` | `false` | Also print each entry with `dart:developer`'s `log`. |
| `databaseName` | `String` | `'qz_log.db'` | Database file name in the platform's databases directory. Ignored when `databasePath` is set. |
| `databasePath` | `String?` | `null` | Full database path; overrides `databaseName`. Use `inMemoryDatabasePath` for an in-memory database. |
| `databaseFactory` | `DatabaseFactory?` | `null` (sqflite) | Factory used to open the database, e.g. `databaseFactoryFfi`. |
| `exportDirectory` | `Directory?` | `null` | Directory for exported files. When `null`, `<base>/<exportFolderName>` is used (see [Platform setup](#platform-setup)). |
| `exportFolderName` | `String` | `'QzLog'` | Folder created inside the default export location. Ignored when `exportDirectory` is set. |

Constants: `QzLogConfig.defaultDatabaseName` (`'qz_log.db'`) and
`QzLogConfig.defaultExportFolderName` (`'QzLog'`).

### `QzLogFilter`

All criteria are optional and combined with AND. `const QzLogFilter()`
matches every entry.

| Field | Type | Description |
| :---- | :--- | :---------- |
| `minLevel` | `QzLogLevel?` | Only entries at least as severe as this level. |
| `levels` | `Set<QzLogLevel>?` | Only entries whose level is one of these. |
| `tag` | `String?` | Only entries with exactly this tag. |
| `search` | `String?` | Only entries whose message or exception contains this text (case-insensitive for ASCII). |
| `from` | `DateTime?` | Only entries created at or after this moment (inclusive). |
| `to` | `DateTime?` | Only entries created before this moment (exclusive). |

Also: `isEmpty` (getter), `copyWith(...)`.

### `QzLogLevel`

| Value | `value` | `label` | Meaning |
| :---- | :-----: | :------ | :------ |
| `QzLogLevel.debug` | 500 | `DEBUG` | Detailed diagnostics, usually only useful while developing. |
| `QzLogLevel.info` | 800 | `INFO` | Normal operation of the app. |
| `QzLogLevel.warning` | 900 | `WARNING` | Something unexpected, but the app keeps working. |
| `QzLogLevel.error` | 1000 | `ERROR` | An operation failed. |
| `QzLogLevel.fatal` | 1200 | `FATAL` | A severe failure that probably prevents the app from working. |

`value` is compatible with `dart:developer` and `package:logging`. Levels
implement `Comparable` and support `>`, `>=`, `<`, `<=`.
`QzLogLevel.fromName(String? name, {QzLogLevel fallback = QzLogLevel.info})`
parses a level name.

### `QzLogExportFormat`

| Value | `extension` | Description |
| :---- | :---------- | :---------- |
| `QzLogExportFormat.txt` | `txt` | Human readable text, one entry per line, exception and stack trace indented below. |
| `QzLogExportFormat.csv` | `csv` | RFC 4180 CSV with a header row; opens in any spreadsheet application. |
| `QzLogExportFormat.json` | `json` | A JSON array with one object per entry. |

### `QzLogModel`

An immutable entry returned by `getAllLogs` and `getLogs`. Implements `==`,
`hashCode` and `toString`.

| Member | Type | Description |
| :----- | :--- | :---------- |
| `id` | `int?` | Auto-incremented id. |
| `createdAt` | `String?` | Creation time, ISO-8601 in local time (`2024-05-01T13:45:10.123`). |
| `dateTime` | `DateTime?` | `createdAt` parsed as a `DateTime` (getter). |
| `log` | `String?` | The message. |
| `exception` | `String?` | Related error, `null` when none was logged. |
| `level` | `QzLogLevel` | Severity. |
| `tag` | `String?` | Optional tag. |
| `stackTrace` | `String?` | Optional stack trace. |
| `toJson()` / `QzLogModel.fromJson(map)` / `copyWith(...)` | | Conversion and copy helpers. |

## Export file formats

The samples below contain the same two entries: an `info` entry and an
`error` entry with an exception and a stack trace.

```dart
await QzLog.info('User signed in', tag: 'auth');
await QzLog.error('Payment failed',
    error: const SocketException('Connection refused'),
    stackTrace: stackTrace,
    tag: 'payment');
```

### TXT

```text
2024-05-01T13:45:10.264980 [INFO] [auth] User signed in
2024-05-01T13:45:12.812390 [ERROR] [payment] Payment failed
  Exception: SocketException: Connection refused
  StackTrace:
    #0      PaymentService.pay (package:my_app/payment.dart:42:7)
    #1      CheckoutPage._onPay (package:my_app/checkout.dart:88:5)
```

### CSV

Columns are `id,createdAt,level,tag,log,exception,stackTrace`, rows end with
CRLF, and values with commas, quotes or line breaks are quoted (RFC 4180).

```csv
id,createdAt,level,tag,log,exception,stackTrace
1,2024-05-01T13:45:10.264980,info,auth,User signed in,,
2,2024-05-01T13:45:12.812390,error,payment,Payment failed,SocketException: Connection refused,"#0      PaymentService.pay (package:my_app/payment.dart:42:7)
#1      CheckoutPage._onPay (package:my_app/checkout.dart:88:5)"
```

### JSON

```json
[
  {
    "id": 1,
    "createdAt": "2024-05-01T13:45:10.264980",
    "level": "info",
    "tag": "auth",
    "log": "User signed in",
    "exception": null,
    "stackTrace": null
  },
  {
    "id": 2,
    "createdAt": "2024-05-01T13:45:12.812390",
    "level": "error",
    "tag": "payment",
    "log": "Payment failed",
    "exception": "SocketException: Connection refused",
    "stackTrace": "#0      PaymentService.pay (package:my_app/payment.dart:42:7)\n#1      CheckoutPage._onPay (package:my_app/checkout.dart:88:5)"
  }
]
```

Each JSON object can be read back with `QzLogModel.fromJson`.

## FAQ / Troubleshooting

**`exportLogs` returns `null`.**
There are no entries matching the filter (or no entries at all). Check with
`QzLog.countLogs(filter: ...)`. `exportLogsAsString` returns an empty TXT,
a CSV with only the header, or `[]` in the same situation.

**My `debug` entries are not stored.**
They are below `QzLogConfig.minLevel`. The default is `QzLogLevel.debug`, so
check whether you configured a higher level (for example only in release).

**Where is the exported file on Android? I can't find it in `Download`.**
Since 2.0.0 files go to `Android/data/<your.package>/files/QzLog`, which
needs no permission. Use `QzLog.getExportDirectory()` to get the exact path,
or share the file with `share_plus`. To write elsewhere, pass
`directory:` (and handle any permission that location needs yourself).

**The files don't show up in the iOS Files app.**
Add `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace` to
`Info.plist` (see [iOS](#ios)).

**`databaseFactory not initialized` / `MissingPluginException` on Windows,
Linux or in unit tests.**
The default `sqflite` plugin is not available there. Call `sqfliteFfiInit()`
and pass `databaseFactoryFfi` (or `databaseFactoryFfiNoIsolate` in tests) to
`QzLogConfig(databaseFactory: ...)`. See
[Windows and Linux](#windows-and-linux-ffi) and
[Unit testing](#unit-testing-with-sqflite_common_ffi).

**Does logging slow down my app?**
Each call is an asynchronous SQLite insert. If you use `maxEntries` or
`maxAge`, a cleanup query runs after each insert. For very chatty logs, raise
`minLevel` in release builds and avoid logging inside tight loops.

**Do I have to `await` every log call?**
No. Awaiting guarantees the entry is stored before you continue (useful in
tests or right before exporting). Inside synchronous callbacks use
`unawaited(QzLog.error(...))`.

**How do I reset an option to `null` with `copyWith`?**
`copyWith` cannot set a field back to `null` (for example to remove
`maxEntries`). Create a new `QzLogConfig` instead.

**How do I see logs in the console while developing?**
Set `printToConsole: true`. Entries are printed with `dart:developer`'s
`log`, named `QzLog` or `QzLog/<tag>`, and show up in the DevTools logging
view and the IDE debug console.

**Is the web supported?**
No. The package uses `dart:io` and `sqflite`, which are not available on the
web.

**Can I keep logs only in memory?**
Yes: `QzLogConfig(databasePath: inMemoryDatabasePath)` (the constant comes
from `sqflite`). Entries are lost when the connection is closed or the app
restarts.

## Migrating from 1.x

Version 2.0.0 keeps the 1.x methods, but a few things changed:

- **Exports are written to an app-specific directory** instead of the public
  `Download/QzLog` folder (see
  [Export](#export-to-txt-csv-or-json-and-share-the-file)). Writing to public
  storage required `MANAGE_EXTERNAL_STORAGE`, which Google Play restricts,
  and broke on iOS. If you need another location, pass `directory:` to
  `exportLogs` and handle any permission yourself.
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

A complete example app is available in the
[example](https://github.com/jhonathanqz/QzLog/tree/main/example) folder.

## Contributing

Contributions are welcome!

1. Open an [issue](https://github.com/jhonathanqz/QzLog/issues) to report a
   bug or discuss a feature before starting larger changes.
2. Fork the repository and create a branch from `main`.
3. Make your change, with tests in `test/` when it affects behavior.
4. Make sure everything passes:

   ```sh
   flutter pub get
   dart format .
   flutter analyze
   flutter test
   ```

5. Add an entry to `CHANGELOG.md` and open a pull request describing the
   change.

If QzLog is useful to you, you can also support its development:

<a href="https://buymeacoffee.com/jhonathanqr" target="_blank">
  <img src="https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png" alt="Buy Me A Coffee" height="41" width="174">
</a>

## License

Released under the [MIT License](https://github.com/jhonathanqz/QzLog/blob/main/LICENSE).
Made by [Jhonathan Queiroz](https://github.com/jhonathanqz).
