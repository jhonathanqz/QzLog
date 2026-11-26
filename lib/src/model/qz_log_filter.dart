import 'qz_log_level.dart';

/// Criteria used to select log entries when querying, counting, deleting or
/// exporting logs.
///
/// All criteria are optional and combined with a logical AND. An empty filter
/// (`const QzLogFilter()`) matches every entry.
///
/// ```dart
/// final errorsToday = await QzLog.getLogs(
///   filter: QzLogFilter(
///     minLevel: QzLogLevel.error,
///     from: DateTime.now().subtract(const Duration(days: 1)),
///   ),
/// );
/// ```
class QzLogFilter {
  /// Creates a filter.
  const QzLogFilter({
    this.minLevel,
    this.levels,
    this.tag,
    this.search,
    this.from,
    this.to,
  });

  /// Only entries at least as severe as this level.
  final QzLogLevel? minLevel;

  /// Only entries whose level is one of these.
  final Set<QzLogLevel>? levels;

  /// Only entries with exactly this tag.
  final String? tag;

  /// Only entries whose message or exception contains this text
  /// (case-insensitive for ASCII characters).
  final String? search;

  /// Only entries created at or after this moment.
  final DateTime? from;

  /// Only entries created before this moment.
  final DateTime? to;

  /// Whether this filter has no criteria and therefore matches every entry.
  bool get isEmpty =>
      minLevel == null &&
      levels == null &&
      tag == null &&
      (search == null || search!.isEmpty) &&
      from == null &&
      to == null;

  /// Returns a copy of this filter with the given fields replaced.
  QzLogFilter copyWith({
    QzLogLevel? minLevel,
    Set<QzLogLevel>? levels,
    String? tag,
    String? search,
    DateTime? from,
    DateTime? to,
  }) =>
      QzLogFilter(
        minLevel: minLevel ?? this.minLevel,
        levels: levels ?? this.levels,
        tag: tag ?? this.tag,
        search: search ?? this.search,
        from: from ?? this.from,
        to: to ?? this.to,
      );

  @override
  String toString() => 'QzLogFilter(minLevel: $minLevel, levels: $levels, '
      'tag: $tag, search: $search, from: $from, to: $to)';
}
