/// File format used when exporting logs.
enum QzLogExportFormat {
  /// Human readable text, one entry per line
  /// (`2024-05-01T13:45:10.123 [ERROR] [tag] message`), with the exception
  /// and the stack trace indented below the entry.
  txt('txt'),

  /// Comma separated values (RFC 4180) with a header row. Opens in any
  /// spreadsheet application.
  csv('csv'),

  /// A JSON array of objects, one per entry.
  json('json');

  const QzLogExportFormat(this.extension);

  /// File extension, without the leading dot.
  final String extension;
}
