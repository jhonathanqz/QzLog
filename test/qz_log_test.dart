import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:qz_log/qz_log.dart';
import 'package:qz_log/src/database/helper/database_helper.dart';
import 'package:qz_log/src/export/log_formatter.dart';
import 'package:qz_log/src/repository/qz_log_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late Directory exportDir;

  Future<void> configure({
    QzLogLevel minLevel = QzLogLevel.debug,
    int? maxEntries,
    Duration? maxAge,
    String dbName = 'test.db',
  }) =>
      QzLog.configure(
        QzLogConfig(
          databaseFactory: databaseFactoryFfiNoIsolate,
          databasePath: p.join(tempDir.path, dbName),
          exportDirectory: exportDir,
          minLevel: minLevel,
          maxEntries: maxEntries,
          maxAge: maxAge,
        ),
      );

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('qz_log_test_');
    exportDir = Directory(p.join(tempDir.path, 'exports'));
    await configure();
  });

  tearDown(() async {
    await QzLog.close();
    await tempDir.delete(recursive: true);
  });

  group('insert and query', () {
    test('starts empty', () async {
      expect(await QzLog.logExists(), isFalse);
      expect(await QzLog.getAllLogs(), isEmpty);
      expect(await QzLog.countLogs(), 0);
    });

    test('insertLog keeps the legacy signature and defaults to info', () async {
      await QzLog.insertLog(log: 'Test Log', exception: 'Function insert');

      final logs = await QzLog.getAllLogs();
      expect(logs, hasLength(1));
      expect(logs.single.id, isNotNull);
      expect(logs.single.log, 'Test Log');
      expect(logs.single.exception, 'Function insert');
      expect(logs.single.level, QzLogLevel.info);
      expect(logs.single.dateTime, isNotNull);
      expect(await QzLog.logExists(), isTrue);
    });

    test('a missing exception stays null', () async {
      await QzLog.info('no exception');
      expect((await QzLog.getAllLogs()).single.exception, isNull);
    });

    test('level helpers store level, tag, error and stack trace', () async {
      final stackTrace = StackTrace.current;
      await QzLog.debug('d', tag: 'a');
      await QzLog.info('i', tag: 'a');
      await QzLog.warning('w', tag: 'b');
      await QzLog.error('e', error: StateError('boom'), stackTrace: stackTrace);
      await QzLog.fatal('f');

      final logs = await QzLog.getAllLogs();
      expect(logs.map((e) => e.level), QzLogLevel.values);
      expect(logs.map((e) => e.log), ['d', 'i', 'w', 'e', 'f']);
      expect(logs[0].tag, 'a');
      expect(logs[2].tag, 'b');
      expect(logs[3].exception, contains('boom'));
      expect(logs[3].stackTrace, stackTrace.toString());
    });

    test('entries below minLevel are ignored', () async {
      await configure(minLevel: QzLogLevel.warning);
      await QzLog.debug('ignored');
      await QzLog.info('ignored');
      await QzLog.warning('kept');
      await QzLog.error('kept');

      expect((await QzLog.getAllLogs()).map((e) => e.log), ['kept', 'kept']);
    });

    test('concurrent writes share a single connection', () async {
      await Future.wait([
        for (var i = 0; i < 50; i++) QzLog.info('log $i'),
      ]);
      expect(await QzLog.countLogs(), 50);
    });
  });

  group('filters and pagination', () {
    setUp(() async {
      await QzLog.debug('debug message', tag: 'net');
      await QzLog.info('info message', tag: 'ui');
      await QzLog.warning('warning 100%', tag: 'net');
      await QzLog.error('error message', error: 'SocketException', tag: 'net');
    });

    test('minLevel', () async {
      final logs = await QzLog.getLogs(
        filter: const QzLogFilter(minLevel: QzLogLevel.warning),
      );
      expect(logs.map((e) => e.level), [QzLogLevel.warning, QzLogLevel.error]);
    });

    test('levels', () async {
      final logs = await QzLog.getLogs(
        filter: const QzLogFilter(levels: {QzLogLevel.debug, QzLogLevel.error}),
      );
      expect(logs.map((e) => e.log), ['debug message', 'error message']);
    });

    test('minLevel combined with levels may match nothing', () async {
      final count = await QzLog.countLogs(
        filter: const QzLogFilter(
          minLevel: QzLogLevel.error,
          levels: {QzLogLevel.debug},
        ),
      );
      expect(count, 0);
    });

    test('tag', () async {
      expect(await QzLog.countLogs(filter: const QzLogFilter(tag: 'net')), 3);
    });

    test('search matches message and exception, escaping wildcards', () async {
      expect(
        await QzLog.countLogs(filter: const QzLogFilter(search: 'socket')),
        1,
      );
      expect(await QzLog.countLogs(filter: const QzLogFilter(search: '%')), 1);
      expect(await QzLog.countLogs(filter: const QzLogFilter(search: '_')), 0);
    });

    test('date range', () async {
      final now = DateTime.now();
      expect(
        await QzLog.countLogs(
          filter: QzLogFilter(from: now.subtract(const Duration(minutes: 1))),
        ),
        4,
      );
      expect(
        await QzLog.countLogs(
          filter: QzLogFilter(to: now.subtract(const Duration(minutes: 1))),
        ),
        0,
      );
    });

    test('limit, offset and order', () async {
      final page = await QzLog.getLogs(limit: 2, offset: 1);
      expect(page.map((e) => e.log), ['info message', 'warning 100%']);

      final newest = await QzLog.getLogs(limit: 1, newestFirst: true);
      expect(newest.single.log, 'error message');

      final skipped = await QzLog.getLogs(offset: 3);
      expect(skipped.single.log, 'error message');
    });

    test('negative limit is rejected', () {
      expect(() => QzLog.getLogs(limit: -1), throwsArgumentError);
    });

    test('deleteLogs removes only matching entries', () async {
      final removed = await QzLog.deleteLogs(
        filter: const QzLogFilter(tag: 'net'),
      );
      expect(removed, 3);
      expect((await QzLog.getAllLogs()).single.log, 'info message');
    });

    test('deleteLogsOlderThan keeps recent entries', () async {
      expect(await QzLog.deleteLogsOlderThan(const Duration(hours: 1)), 0);
      expect(await QzLog.countLogs(), 4);
    });

    test('deleteLogFromDatabase removes everything', () async {
      await QzLog.deleteLogFromDatabase();
      expect(await QzLog.logExists(), isFalse);
    });
  });

  group('retention', () {
    test('maxEntries keeps only the newest entries', () async {
      await configure(maxEntries: 3);
      for (var i = 0; i < 10; i++) {
        await QzLog.info('log $i');
      }
      expect(
        (await QzLog.getAllLogs()).map((e) => e.log),
        ['log 7', 'log 8', 'log 9'],
      );
    });

    test('maxAge removes old entries', () async {
      final db = await DatabaseHelper.database;
      await db.insert(DatabaseStrings.logTable, {
        'createdAt': formatTimestamp(
          DateTime.now().subtract(const Duration(days: 10)),
        ),
        'log': 'old',
        'level': 'info',
      });
      await configure(maxAge: const Duration(days: 7));
      await QzLog.info('new');

      expect((await QzLog.getAllLogs()).map((e) => e.log), ['new']);
    });
  });

  group('migration', () {
    test('upgrades a version 1 database and keeps its data', () async {
      await QzLog.close();
      final path = p.join(tempDir.path, 'legacy.db');
      final legacy = await databaseFactoryFfiNoIsolate.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE Qzlog (id INTEGER PRIMARY KEY AUTOINCREMENT, '
            'createdAt TEXT, log TEXT, exception TEXT)',
          ),
        ),
      );
      await legacy.insert('Qzlog', {
        'createdAt': '2022-03-01 10:20:30.123456',
        'log': 'legacy log',
        'exception': 'legacy exception',
      });
      await legacy.close();

      await configure(dbName: 'legacy.db');
      final logs = await QzLog.getAllLogs();
      expect(logs.single.log, 'legacy log');
      expect(logs.single.exception, 'legacy exception');
      expect(logs.single.level, QzLogLevel.info);
      expect(logs.single.createdAt, '2022-03-01T10:20:30.123456');
      expect(logs.single.dateTime, DateTime(2022, 3, 1, 10, 20, 30, 123, 456));

      await QzLog.error('new entry', tag: 'after-upgrade');
      expect(await QzLog.countLogs(), 2);
    });
  });

  group('export', () {
    test('returns null when there is nothing to export', () async {
      expect(await QzLog.exportLogs(), isNull);
      expect(exportDir.existsSync(), isFalse);
    });

    test('txt', () async {
      await QzLog.info('hello', tag: 'ui');
      await QzLog.error('failed', error: 'Exception: x');

      final file = await QzLog.exportLogs(fileName: 'report');
      expect(file, isNotNull);
      expect(p.basename(file!.path), 'report.txt');
      expect(p.dirname(file.path), exportDir.path);

      final lines = await file.readAsLines();
      expect(lines[0], endsWith(' [INFO] [ui] hello'));
      expect(lines[1], endsWith(' [ERROR] failed'));
      expect(lines[2], '  Exception: Exception: x');
    });

    test('csv escapes fields and has a header', () async {
      await QzLog.insertLog(log: 'a, "quoted"\nvalue', exception: 'e');

      final file = await QzLog.exportLogs(format: QzLogExportFormat.csv);
      final content = await file!.readAsString();
      expect(p.extension(file.path), '.csv');
      expect(
        content,
        startsWith('id,createdAt,level,tag,log,exception,stackTrace\r\n'),
      );
      expect(content, contains(',info,,"a, ""quoted""\nvalue",e,\r\n'));
    });

    test('json round-trips through QzLogModel.fromJson', () async {
      await QzLog.warning('w', tag: 't');
      await QzLog.error('e', error: 'x');

      final file = await QzLog.exportLogs(format: QzLogExportFormat.json);
      final decoded = jsonDecode(await file!.readAsString()) as List;
      final models = decoded
          .map((e) => QzLogModel.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(models, await QzLog.getAllLogs());
    });

    test('exports large data sets across pages', () async {
      final db = await DatabaseHelper.database;
      final batch = db.batch();
      final total = QzLogRepository.exportPageSize * 2 + 7;
      for (var i = 0; i < total; i++) {
        batch.insert(DatabaseStrings.logTable, {
          'createdAt': formatTimestamp(DateTime.now()),
          'log': 'log $i',
          'level': 'info',
        });
      }
      await batch.commit(noResult: true);

      final json = await QzLog.exportLogsAsString(
        format: QzLogExportFormat.json,
      );
      final decoded = jsonDecode(json) as List;
      expect(decoded, hasLength(total));
      expect((decoded.last as Map)['log'], 'log ${total - 1}');
    });

    test('respects the filter and a custom directory', () async {
      await QzLog.info('info');
      await QzLog.error('error');
      final custom = Directory(p.join(tempDir.path, 'custom'));

      final file = await QzLog.exportLogs(
        filter: const QzLogFilter(minLevel: QzLogLevel.error),
        directory: custom,
      );
      expect(p.dirname(file!.path), custom.path);
      final content = await file.readAsString();
      expect(content, contains('error'));
      expect(content, isNot(contains('[INFO]')));

      expect(
        await QzLog.exportLogs(
          filter: const QzLogFilter(tag: 'missing'),
          directory: custom,
        ),
        isNull,
      );
    });

    test('lists and deletes exported files', () async {
      await QzLog.info('x');
      await QzLog.exportLogs(fileName: 'one');
      await QzLog.exportLogs(fileName: 'two', format: QzLogExportFormat.csv);

      final files = await QzLog.getExportedFiles();
      expect(
        files.map((f) => p.basename(f.path)).toSet(),
        {'one.txt', 'two.csv'},
      );

      await QzLog.deleteAllFiles();
      expect(exportDir.existsSync(), isFalse);
      expect(await QzLog.getExportedFiles(), isEmpty);
      expect(await QzLog.countLogs(), 1);
    });

    test('deleteAll clears database and files', () async {
      await QzLog.info('x');
      await QzLog.exportLogs();
      await QzLog.deleteAll();
      expect(await QzLog.logExists(), isFalse);
      expect(exportDir.existsSync(), isFalse);
    });

    test('exportLogsAsString without logs', () async {
      expect(await QzLog.exportLogsAsString(), isEmpty);
      expect(
        await QzLog.exportLogsAsString(format: QzLogExportFormat.json),
        '[]\n',
      );
    });
  });

  group('helpers', () {
    test('buildFileName sanitizes and appends the extension', () {
      expect(
        QzLogRepository.buildFileName(QzLogExportFormat.txt, 'a/b:c'),
        'a_b_c.txt',
      );
      expect(
        QzLogRepository.buildFileName(QzLogExportFormat.csv, 'x.csv'),
        'x.csv',
      );
      expect(
        QzLogRepository.buildFileName(QzLogExportFormat.json),
        matches(RegExp(r'^QzLog_\d{8}_\d{6}\.json$')),
      );
      expect(
        QzLogRepository.buildFileName(QzLogExportFormat.txt, '..'),
        'QzLog.txt',
      );
    });

    test('escapeCsv', () {
      expect(LogFormatter.escapeCsv(null), '');
      expect(LogFormatter.escapeCsv('plain'), 'plain');
      expect(LogFormatter.escapeCsv('a,b'), '"a,b"');
      expect(LogFormatter.escapeCsv('say "hi"'), '"say ""hi"""');
    });

    test('QzLogLevel ordering and parsing', () {
      expect(QzLogLevel.error > QzLogLevel.warning, isTrue);
      expect(QzLogLevel.debug <= QzLogLevel.debug, isTrue);
      expect(QzLogLevel.fromName('ERROR'), QzLogLevel.error);
      expect(QzLogLevel.fromName('unknown'), QzLogLevel.info);
      expect(QzLogLevel.fromName(null), QzLogLevel.info);
    });

    test('QzLogModel json and copyWith', () {
      const model = QzLogModel(
        id: 1,
        createdAt: '2024-01-02T03:04:05.000',
        log: 'm',
        level: QzLogLevel.warning,
        tag: 't',
      );
      expect(QzLogModel.fromJson(model.toJson()), model);
      expect(model.copyWith(log: 'n').log, 'n');
      expect(model.copyWith(log: 'n').tag, 't');
      expect(model.dateTime, DateTime(2024, 1, 2, 3, 4, 5));
    });

    test('deprecated checkAndRequestPermission is a no-op', () async {
      // ignore: deprecated_member_use_from_same_package
      await QzLog.checkAndRequestPermission();
    });
  });
}
