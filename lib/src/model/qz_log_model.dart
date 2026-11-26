import 'qz_log_level.dart';

/// A single log entry stored by QzLog.
///
/// Instances are returned by `QzLog.getAllLogs` and `QzLog.getLogs`.
class QzLogModel {
  /// Creates a log entry.
  const QzLogModel({
    this.id,
    this.createdAt,
    this.log,
    this.exception,
    this.level = QzLogLevel.info,
    this.tag,
    this.stackTrace,
  });

  /// Creates an entry from a database row or from a map produced by [toJson].
  factory QzLogModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    return QzLogModel(
      id: id is int ? id : int.tryParse('${id ?? ''}'),
      createdAt: json['createdAt'] as String?,
      log: (json['log'] as String?) ?? '',
      exception: json['exception'] as String?,
      level: QzLogLevel.fromName(json['level'] as String?),
      tag: json['tag'] as String?,
      stackTrace: json['stackTrace'] as String?,
    );
  }

  /// Auto-incremented identifier assigned by the database.
  final int? id;

  /// Creation time as an ISO-8601 string in the device's local time,
  /// for example `2024-05-01T13:45:10.123`.
  ///
  /// Use [dateTime] to get it as a [DateTime].
  final String? createdAt;

  /// The logged message.
  final String? log;

  /// Optional description of the error or exception related to the entry.
  final String? exception;

  /// Severity of the entry.
  final QzLogLevel level;

  /// Optional tag used to group entries (for example a feature or class name).
  final String? tag;

  /// Optional stack trace related to the entry.
  final String? stackTrace;

  /// [createdAt] parsed as a [DateTime], or `null` if it can't be parsed.
  DateTime? get dateTime =>
      createdAt == null ? null : DateTime.tryParse(createdAt!);

  /// Returns a copy of this entry with the given fields replaced.
  QzLogModel copyWith({
    int? id,
    String? createdAt,
    String? log,
    String? exception,
    QzLogLevel? level,
    String? tag,
    String? stackTrace,
  }) =>
      QzLogModel(
        id: id ?? this.id,
        createdAt: createdAt ?? this.createdAt,
        log: log ?? this.log,
        exception: exception ?? this.exception,
        level: level ?? this.level,
        tag: tag ?? this.tag,
        stackTrace: stackTrace ?? this.stackTrace,
      );

  /// Converts the entry to a JSON compatible map.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'createdAt': createdAt,
        'level': level.name,
        'tag': tag,
        'log': log,
        'exception': exception,
        'stackTrace': stackTrace,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QzLogModel &&
          other.id == id &&
          other.createdAt == createdAt &&
          other.log == log &&
          other.exception == exception &&
          other.level == level &&
          other.tag == tag &&
          other.stackTrace == stackTrace;

  @override
  int get hashCode =>
      Object.hash(id, createdAt, log, exception, level, tag, stackTrace);

  @override
  String toString() => 'QzLogModel(id: $id, createdAt: $createdAt, '
      'level: ${level.name}, tag: $tag, log: $log, exception: $exception)';
}
