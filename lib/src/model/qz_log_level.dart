/// Severity of a log entry, ordered from the least to the most severe.
///
/// Levels can be compared with [operator >=] and friends, which makes it easy
/// to filter entries by a minimum severity:
///
/// ```dart
/// if (level >= QzLogLevel.warning) { ... }
/// ```
enum QzLogLevel implements Comparable<QzLogLevel> {
  /// Detailed diagnostic information, usually only useful while developing.
  debug(500, 'DEBUG'),

  /// General information about the normal operation of the app.
  info(800, 'INFO'),

  /// Something unexpected happened, but the app can keep working.
  warning(900, 'WARNING'),

  /// An operation failed.
  error(1000, 'ERROR'),

  /// A severe failure that probably prevents the app from working.
  fatal(1200, 'FATAL');

  const QzLogLevel(this.value, this.label);

  /// Numeric severity, compatible with the values used by `dart:developer`
  /// and `package:logging`.
  final int value;

  /// Upper case label used when the entry is exported as text.
  final String label;

  /// Returns the level whose [name] matches [name], or [fallback] when the
  /// value is `null` or unknown.
  static QzLogLevel fromName(
    String? name, {
    QzLogLevel fallback = QzLogLevel.info,
  }) {
    if (name == null) return fallback;
    final normalized = name.trim().toLowerCase();
    for (final level in values) {
      if (level.name == normalized) return level;
    }
    return fallback;
  }

  @override
  int compareTo(QzLogLevel other) => value.compareTo(other.value);

  /// Whether this level is more severe than [other].
  bool operator >(QzLogLevel other) => value > other.value;

  /// Whether this level is at least as severe as [other].
  bool operator >=(QzLogLevel other) => value >= other.value;

  /// Whether this level is less severe than [other].
  bool operator <(QzLogLevel other) => value < other.value;

  /// Whether this level is at most as severe as [other].
  bool operator <=(QzLogLevel other) => value <= other.value;
}
