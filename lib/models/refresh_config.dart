/// Supported time units for auto-refresh polling intervals.
enum RefreshUnit {
  seconds,
  minutes,
  hours;

  /// Human-readable plural label for dropdowns and labels.
  String get displayLabel {
    switch (this) {
      case RefreshUnit.seconds:
        return 'Seconds';
      case RefreshUnit.minutes:
        return 'Minutes';
      case RefreshUnit.hours:
        return 'Hours';
    }
  }

  /// Compact suffix used in chips and compact readouts.
  String get shortLabel {
    switch (this) {
      case RefreshUnit.seconds:
        return 's';
      case RefreshUnit.minutes:
        return 'm';
      case RefreshUnit.hours:
        return 'h';
    }
  }

  /// Conversion multiplier from this unit into seconds.
  int get multiplierSeconds {
    switch (this) {
      case RefreshUnit.seconds:
        return 1;
      case RefreshUnit.minutes:
        return 60;
      case RefreshUnit.hours:
        return 3600;
    }
  }

  /// Canonical storage key for persistence (e.g., SharedPreferences).
  String toStorageString() => name;

  /// Restores a [RefreshUnit] from persisted storage, returning [fallback] if
  /// unrecognized or null.
  static RefreshUnit fromStorageString(
    String? value, {
    RefreshUnit fallback = RefreshUnit.minutes,
  }) {
    if (value == null) return fallback;
    switch (value.trim().toLowerCase()) {
      case 'seconds':
      case 'second':
      case 's':
        return RefreshUnit.seconds;
      case 'minutes':
      case 'minute':
      case 'm':
        return RefreshUnit.minutes;
      case 'hours':
      case 'hour':
      case 'h':
        return RefreshUnit.hours;
      default:
        return fallback;
    }
  }
}

/// Quick-select preset for auto-refresh interval controls.
class RefreshPreset {
  final String label;
  final int value;
  final RefreshUnit unit;

  const RefreshPreset({
    required this.label,
    required this.value,
    required this.unit,
  });

  /// Standard preset chips displayed in the refresh bar and settings.
  static const List<RefreshPreset> defaults = <RefreshPreset>[
    RefreshPreset(label: '30s', value: 30, unit: RefreshUnit.seconds),
    RefreshPreset(label: '1m', value: 1, unit: RefreshUnit.minutes),
    RefreshPreset(label: '5m', value: 5, unit: RefreshUnit.minutes),
    RefreshPreset(label: '15m', value: 15, unit: RefreshUnit.minutes),
    RefreshPreset(label: '1h', value: 1, unit: RefreshUnit.hours),
  ];

  int get totalSeconds => value * unit.multiplierSeconds;

  RefreshConfig toConfig({bool autoRefreshEnabled = true}) {
    return RefreshConfig.clamped(
      intervalValue: value,
      unit: unit,
      autoRefreshEnabled: autoRefreshEnabled,
    );
  }

  bool matches(RefreshConfig config) {
    return config.intervalValue == value && config.unit == unit;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RefreshPreset &&
        other.label == label &&
        other.value == value &&
        other.unit == unit;
  }

  @override
  int get hashCode => Object.hash(label, value, unit);

  @override
  String toString() => 'RefreshPreset($label)';
}

/// Immutable auto-refresh configuration that guarantees a minimum 10s interval.
class RefreshConfig {
  static const int minIntervalSeconds = 10;

  static const RefreshConfig defaultConfig = RefreshConfig._(
    intervalValue: 5,
    unit: RefreshUnit.minutes,
    autoRefreshEnabled: true,
  );

  final int intervalValue;
  final RefreshUnit unit;
  final bool autoRefreshEnabled;

  const RefreshConfig._({
    required this.intervalValue,
    required this.unit,
    required this.autoRefreshEnabled,
  });

  /// Constructs a clamped [RefreshConfig] with defaults (5 minutes, enabled).
  factory RefreshConfig({
    int intervalValue = 5,
    RefreshUnit unit = RefreshUnit.minutes,
    bool autoRefreshEnabled = true,
  }) {
    return RefreshConfig.clamped(
      intervalValue: intervalValue,
      unit: unit,
      autoRefreshEnabled: autoRefreshEnabled,
    );
  }

  /// Constructs a [RefreshConfig] clamping [intervalValue] so [totalSeconds]
  /// is always >= [minIntervalSeconds].
  ///
  /// - When [unit] is [RefreshUnit.seconds], values < 10 clamp to 10.
  /// - When [unit] is [RefreshUnit.minutes] or [RefreshUnit.hours], values < 1
  ///   clamp to 1.
  factory RefreshConfig.clamped({
    required int intervalValue,
    required RefreshUnit unit,
    bool autoRefreshEnabled = true,
  }) {
    return RefreshConfig._(
      intervalValue: clampValue(intervalValue, unit),
      unit: unit,
      autoRefreshEnabled: autoRefreshEnabled,
    );
  }

  static int minValueForUnit(RefreshUnit unit) {
    return unit == RefreshUnit.seconds ? minIntervalSeconds : 1;
  }

  static int clampValue(int value, RefreshUnit unit) {
    final minVal = minValueForUnit(unit);
    return value < minVal ? minVal : value;
  }

  /// Effective polling interval in whole seconds (always >= 10).
  int get totalSeconds => intervalValue * unit.multiplierSeconds;

  /// Effective polling interval as a [Duration] (always >= 10 seconds).
  Duration get duration => Duration(seconds: totalSeconds);

  /// True when the total interval is at the global 10-second floor.
  bool get isAtMinimum => totalSeconds <= minIntervalSeconds;

  /// True when [intervalValue] is at the floor for the current [unit].
  bool get isAtUnitMinimum => intervalValue <= minValueForUnit(unit);

  /// Compact string such as `30s`, `5m`, or `1h`.
  String get formattedLabel => '$intervalValue${unit.shortLabel}';

  /// Stepper helper that increases [intervalValue] by [step].
  RefreshConfig increment({int step = 1}) {
    final delta = step < 1 ? 1 : step;
    return RefreshConfig.clamped(
      intervalValue: intervalValue + delta,
      unit: unit,
      autoRefreshEnabled: autoRefreshEnabled,
    );
  }

  /// Stepper helper that decreases [intervalValue] by [step] while respecting
  /// the 10-second minimum invariant.
  RefreshConfig decrement({int step = 1}) {
    final delta = step < 1 ? 1 : step;
    return RefreshConfig.clamped(
      intervalValue: intervalValue - delta,
      unit: unit,
      autoRefreshEnabled: autoRefreshEnabled,
    );
  }

  /// Returns a clamped copy with any overridden fields applied.
  RefreshConfig copyWith({
    int? intervalValue,
    RefreshUnit? unit,
    bool? autoRefreshEnabled,
  }) {
    return RefreshConfig.clamped(
      intervalValue: intervalValue ?? this.intervalValue,
      unit: unit ?? this.unit,
      autoRefreshEnabled: autoRefreshEnabled ?? this.autoRefreshEnabled,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'interval_value': intervalValue,
      'unit': unit.toStorageString(),
      'auto_refresh_enabled': autoRefreshEnabled,
    };
  }

  factory RefreshConfig.fromJson(Map<String, dynamic> json) {
    final rawValue = json['interval_value'] ?? json['intervalValue'];
    final parsedValue = rawValue is num
        ? rawValue.toInt()
        : int.tryParse(rawValue?.toString() ?? '') ?? 5;
    final parsedUnit = RefreshUnit.fromStorageString(
      json['unit']?.toString(),
    );
    final rawEnabled =
        json['auto_refresh_enabled'] ?? json['autoRefreshEnabled'];
    final enabled = rawEnabled is bool ? rawEnabled : true;

    return RefreshConfig.clamped(
      intervalValue: parsedValue,
      unit: parsedUnit,
      autoRefreshEnabled: enabled,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RefreshConfig &&
        other.intervalValue == intervalValue &&
        other.unit == unit &&
        other.autoRefreshEnabled == autoRefreshEnabled;
  }

  @override
  int get hashCode => Object.hash(intervalValue, unit, autoRefreshEnabled);

  @override
  String toString() {
    return 'RefreshConfig(interval: $formattedLabel, '
        'totalSeconds: $totalSeconds, autoRefreshEnabled: $autoRefreshEnabled)';
  }
}
