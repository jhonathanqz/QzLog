import 'dart:developer';

import 'package:flutter/material.dart';
import 'package:qz_log/qz_log.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Optional: configure once before using QzLog.
  await QzLog.configure(
    const QzLogConfig(
      maxEntries: 5000,
      maxAge: Duration(days: 30),
      printToConsole: true,
    ),
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QzLog',
      theme: ThemeData(colorSchemeSeed: Colors.blue, useMaterial3: true),
      home: const MyHomePage(title: 'QzLog example'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;
  QzLogLevel _level = QzLogLevel.info;
  QzLogLevel? _minLevelFilter;
  QzLogExportFormat _format = QzLogExportFormat.txt;
  List<QzLogModel> _logs = const [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  QzLogFilter get _filter => QzLogFilter(minLevel: _minLevelFilter);

  Future<void> _refresh() async {
    try {
      final logs = await QzLog.getLogs(
        filter: _filter,
        limit: 200,
        newestFirst: true,
      );
      if (mounted) setState(() => _logs = logs);
    } catch (e) {
      log('Error to load logs: $e');
    }
  }

  Future<void> _insertLog() async {
    _counter++;
    try {
      await QzLog.insertLog(
        log: 'Test Log $_counter',
        exception: _level >= QzLogLevel.error ? 'Function insert' : null,
        level: _level,
        tag: 'example',
        stackTrace: _level >= QzLogLevel.error ? StackTrace.current : null,
      );
      await _refresh();
    } catch (e) {
      log('Error to insert log: $e');
      _showSnack('Error to insert log', isError: true);
    }
  }

  Future<void> _exportLogs() async {
    try {
      final file = await QzLog.exportLogs(format: _format, filter: _filter);
      if (file == null) {
        _showSnack('There are no logs to export');
        return;
      }
      _showSnack('Exported to ${file.path}');
    } catch (e) {
      log('Error to export log: $e');
      _showSnack('Error to export logs', isError: true);
    }
  }

  Future<void> _run(String success, Future<void> Function() action) async {
    try {
      await action();
      await _refresh();
      _showSnack(success);
    } catch (e) {
      log('Error: $e');
      _showSnack('Error: $e', isError: true);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.red : null,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  Color _levelColor(QzLogLevel level) => switch (level) {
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
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<QzLogLevel>(
                  value: _level,
                  onChanged: (value) => setState(() => _level = value!),
                  items: [
                    for (final level in QzLogLevel.values)
                      DropdownMenuItem(value: level, child: Text(level.label)),
                  ],
                ),
                FilledButton(
                  onPressed: _insertLog,
                  child: const Text('Insert log'),
                ),
                DropdownButton<QzLogExportFormat>(
                  value: _format,
                  onChanged: (value) => setState(() => _format = value!),
                  items: [
                    for (final format in QzLogExportFormat.values)
                      DropdownMenuItem(
                        value: format,
                        child: Text(format.extension.toUpperCase()),
                      ),
                  ],
                ),
                OutlinedButton(
                  onPressed: _exportLogs,
                  child: const Text('Export'),
                ),
                OutlinedButton(
                  onPressed: () => _run(
                    'Logs deleted from database',
                    QzLog.deleteLogFromDatabase,
                  ),
                  child: const Text('Delete logs'),
                ),
                OutlinedButton(
                  onPressed: () =>
                      _run('Exported files deleted', QzLog.deleteAllFiles),
                  child: const Text('Delete files'),
                ),
                OutlinedButton(
                  onPressed: () => _run('Everything deleted', QzLog.deleteAll),
                  child: const Text('Delete all'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Text('Minimum level: '),
                DropdownButton<QzLogLevel?>(
                  value: _minLevelFilter,
                  onChanged: (value) {
                    setState(() => _minLevelFilter = value);
                    _refresh();
                  },
                  items: [
                    const DropdownMenuItem(child: Text('ALL')),
                    for (final level in QzLogLevel.values)
                      DropdownMenuItem(value: level, child: Text(level.label)),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _logs.isEmpty
                ? const Center(child: Text('No logs yet'))
                : ListView.separated(
                    itemCount: _logs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final entry = _logs[index];
                      return ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 6,
                          backgroundColor: _levelColor(entry.level),
                        ),
                        title: Text(entry.log ?? ''),
                        subtitle: Text(
                          [
                            entry.createdAt,
                            entry.level.label,
                            if (entry.tag != null) entry.tag,
                            if (entry.exception != null) entry.exception,
                          ].join(' · '),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
