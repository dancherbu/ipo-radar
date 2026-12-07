import 'recent_ipo.dart';
import 'upcoming_ipo.dart';

/// Immutable point-in-time snapshot of recent and upcoming IPOs.
///
/// [recentIpos] is always sorted via [RecentIpo.sortDefault] upon construction
/// and exposed as an unmodifiable list.
class IpoSnapshot {
  final List<RecentIpo> recentIpos;
  final List<UpcomingIpo> upcomingIpos;
  final DateTime fetchedAt;
  final String sourceLabel;
  final bool isDemoData;

  IpoSnapshot({
    required Iterable<RecentIpo> recentIpos,
    required Iterable<UpcomingIpo> upcomingIpos,
    required this.fetchedAt,
    required this.sourceLabel,
    required this.isDemoData,
  })  : recentIpos = List<RecentIpo>.unmodifiable(
          RecentIpo.sortDefault(recentIpos),
        ),
        upcomingIpos = List<UpcomingIpo>.unmodifiable(upcomingIpos);

  /// Parses an API payload supporting both snake_case
  /// (`recent_ipos`, `upcoming_ipos`, `fetched_at`) and camelCase
  /// (`recentIpos`, `upcomingIpos`, `fetchedAt`) top-level keys.
  factory IpoSnapshot.fromJson(
    Map<String, dynamic> json, {
    String sourceLabel = 'Live API',
    bool isDemoData = false,
    DateTime? fetchedAt,
  }) {
    final rawRecent = json['recent_ipos'] ?? json['recentIpos'];
    final rawUpcoming = json['upcoming_ipos'] ?? json['upcomingIpos'];
    final rawFetchedAt = json['fetched_at'] ?? json['fetchedAt'];

    final recentList = _parseList(rawRecent, RecentIpo.fromJson);
    final upcomingList = _parseList(rawUpcoming, UpcomingIpo.fromJson);

    final resolvedFetchedAt =
        fetchedAt ?? _parseDateTimeOrNull(rawFetchedAt) ?? DateTime.now().toUtc();

    return IpoSnapshot(
      recentIpos: recentList,
      upcomingIpos: upcomingList,
      fetchedAt: resolvedFetchedAt,
      sourceLabel: sourceLabel,
      isDemoData: isDemoData,
    );
  }

  /// Serializes to canonical snake_case JSON.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'recent_ipos': recentIpos.map((e) => e.toJson()).toList(),
      'upcoming_ipos': upcomingIpos.map((e) => e.toJson()).toList(),
      'fetched_at': fetchedAt.toIso8601String(),
      'source_label': sourceLabel,
      'is_demo_data': isDemoData,
    };
  }

  IpoSnapshot copyWith({
    Iterable<RecentIpo>? recentIpos,
    Iterable<UpcomingIpo>? upcomingIpos,
    DateTime? fetchedAt,
    String? sourceLabel,
    bool? isDemoData,
  }) {
    return IpoSnapshot(
      recentIpos: recentIpos ?? this.recentIpos,
      upcomingIpos: upcomingIpos ?? this.upcomingIpos,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      sourceLabel: sourceLabel ?? this.sourceLabel,
      isDemoData: isDemoData ?? this.isDemoData,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is IpoSnapshot &&
        _listEquals(other.recentIpos, recentIpos) &&
        _listEquals(other.upcomingIpos, upcomingIpos) &&
        other.fetchedAt == fetchedAt &&
        other.sourceLabel == sourceLabel &&
        other.isDemoData == isDemoData;
  }

  @override
  int get hashCode => Object.hash(
        Object.hashAll(recentIpos),
        Object.hashAll(upcomingIpos),
        fetchedAt,
        sourceLabel,
        isDemoData,
      );

  @override
  String toString() {
    return 'IpoSnapshot(recentIpos: ${recentIpos.length}, '
        'upcomingIpos: ${upcomingIpos.length}, '
        'fetchedAt: ${fetchedAt.toIso8601String()}, '
        'sourceLabel: $sourceLabel, isDemoData: $isDemoData)';
  }

  static List<T> _parseList<T>(
    dynamic raw,
    T Function(Map<String, dynamic>) parser,
  ) {
    if (raw is! List) return <T>[];
    final items = <T>[];
    for (final entry in raw) {
      if (entry is Map<String, dynamic>) {
        items.add(parser(entry));
      } else if (entry is Map) {
        items.add(parser(Map<String, dynamic>.from(entry)));
      }
    }
    return items;
  }

  static DateTime? _parseDateTimeOrNull(dynamic raw) {
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim());
    }
    return null;
  }

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
