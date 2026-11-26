import 'dart:convert';

import '../model/qz_log_export_format.dart';
import '../model/qz_log_model.dart';

/// Writes log entries to a [StringSink] in one of the [QzLogExportFormat]s.
///
/// Usage: call [writeHeader] once, [writeEntry] for each entry and
/// [writeFooter] once at the end.
class LogFormatter {
  /// Creates a formatter for [format].
  LogFormatter(this.format);

  /// Output format.
  final QzLogExportFormat format;

  static const _csvColumns = [
    'id',
    'createdAt',
    'level',
    'tag',
    'log',
    'exception',
    'stackTrace',
  ];

  static const _jsonEncoder = JsonEncoder.withIndent('  ');

  var _count = 0;

  /// Writes what comes before the first entry.
  void writeHeader(StringSink sink) {
    switch (format) {
      case QzLogExportFormat.txt:
        break;
      case QzLogExportFormat.csv:
        sink.write('${_csvColumns.map(escapeCsv).join(',')}\r\n');
      case QzLogExportFormat.json:
        sink.write('[');
    }
  }

  /// Writes a single entry.
  void writeEntry(StringSink sink, QzLogModel entry) {
    switch (format) {
      case QzLogExportFormat.txt:
        sink.write(formatText(entry));
      case QzLogExportFormat.csv:
        final json = entry.toJson();
        sink.write(
          '${_csvColumns.map((c) => escapeCsv(json[c]?.toString())).join(',')}'
          '\r\n',
        );
      case QzLogExportFormat.json:
        final encoded = _jsonEncoder
            .convert(entry.toJson())
            .split('\n')
            .map((line) => '  $line')
            .join('\n');
        sink.write('${_count == 0 ? '' : ','}\n$encoded');
    }
    _count++;
  }

  /// Writes what comes after the last entry.
  void writeFooter(StringSink sink) {
    if (format == QzLogExportFormat.json) {
      sink.write(_count == 0 ? ']\n' : '\n]\n');
    }
  }

  /// Formats [entry] as human readable text, ending with a line break.
  static String formatText(QzLogModel entry) {
    final buffer = StringBuffer()
      ..write(entry.createdAt ?? '')
      ..write(' [')
      ..write(entry.level.label)
      ..write(']');
    if (entry.tag != null && entry.tag!.isNotEmpty) {
      buffer.write(' [${entry.tag}]');
    }
    buffer.write(' ${entry.log ?? ''}\n');
    final exception = entry.exception;
    if (exception != null && exception.isNotEmpty) {
      buffer.write('  Exception: ${_indent(exception, '    ').trimLeft()}\n');
    }
    final stackTrace = entry.stackTrace;
    if (stackTrace != null && stackTrace.trim().isNotEmpty) {
      buffer
          .write('  StackTrace:\n${_indent(stackTrace.trimRight(), '    ')}\n');
    }
    return buffer.toString();
  }

  static String _indent(String value, String prefix) =>
      value.split('\n').map((line) => '$prefix$line').join('\n');

  /// Escapes [value] as a CSV field according to RFC 4180.
  static String escapeCsv(String? value) {
    if (value == null) return '';
    final needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}
