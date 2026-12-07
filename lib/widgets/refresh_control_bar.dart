import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';

/// Persistent top dashboard control bar for configuring auto-refresh intervals,
/// triggering manual refreshes, and observing live countdown / last-updated telemetry.
class RefreshControlBar extends StatefulWidget {
  final RefreshConfig config;
  final int secondsUntilNextRefresh;
  final DateTime? lastUpdated;
  final bool isRefreshing;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final ValueChanged<int> onIntervalSubmitted;
  final ValueChanged<RefreshUnit> onUnitChanged;
  final ValueChanged<RefreshPreset> onPresetSelected;
  final VoidCallback onToggleAutoRefresh;
  final VoidCallback onManualRefresh;

  const RefreshControlBar({
    super.key,
    required this.config,
    required this.secondsUntilNextRefresh,
    required this.lastUpdated,
    required this.isRefreshing,
    required this.onDecrease,
    required this.onIncrease,
    required this.onIntervalSubmitted,
    required this.onUnitChanged,
    required this.onPresetSelected,
    required this.onToggleAutoRefresh,
    required this.onManualRefresh,
  });

  /// Formats countdown seconds as `MM:SS`, or `HH:MM:SS` when >= 1 hour.
  static String formatCountdown(int totalSeconds) {
    final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return '$hh:$mm:$ss';
    }
    return '$mm:$ss';
  }

  /// Formats [lastUpdated] as `Updated HH:mm:ss` or `Never`.
  static String formatLastUpdated(DateTime? lastUpdated) {
    if (lastUpdated == null) return 'Never';
    final localTime = lastUpdated.toLocal();
    return 'Updated ${DateFormat('HH:mm:ss').format(localTime)}';
  }

  @override
  State<RefreshControlBar> createState() => _RefreshControlBarState();
}

class _RefreshControlBarState extends State<RefreshControlBar> {
  late final TextEditingController _intervalController;
  late final FocusNode _intervalFocusNode;
  bool _isBelowMinHint = false;

  @override
  void initState() {
    super.initState();
    _intervalController = TextEditingController(
      text: widget.config.intervalValue.toString(),
    );
    _intervalFocusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant RefreshControlBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newText = widget.config.intervalValue.toString();
    final configChanged =
        oldWidget.config.intervalValue != widget.config.intervalValue ||
            oldWidget.config.unit != widget.config.unit;
    if (configChanged && _intervalController.text != newText) {
      _intervalController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newText.length),
      );
      if (_isBelowMinHint) {
        _isBelowMinHint = false;
      }
    }
  }

  @override
  void dispose() {
    _intervalFocusNode.removeListener(_handleFocusChange);
    _intervalFocusNode.dispose();
    _intervalController.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!_intervalFocusNode.hasFocus) {
      _commitInput(fromBlur: true);
    }
  }

  void _handleInputChanged(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _isBelowMinHint = widget.config.unit == RefreshUnit.seconds;
      });
      return;
    }

    final parsed = int.tryParse(trimmed);
    if (parsed == null) return;

    final minVal = RefreshConfig.minValueForUnit(widget.config.unit);
    if (parsed < minVal) {
      if (!_isBelowMinHint) {
        setState(() => _isBelowMinHint = true);
      }
      return;
    }

    if (_isBelowMinHint) {
      setState(() => _isBelowMinHint = false);
    }
    if (parsed != widget.config.intervalValue) {
      widget.onIntervalSubmitted(parsed);
    }
  }

  void _commitInput({required bool fromBlur}) {
    final trimmed = _intervalController.text.trim();
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      final fallback = widget.config.intervalValue.toString();
      _intervalController.value = TextEditingValue(
        text: fallback,
        selection: TextSelection.collapsed(offset: fallback.length),
      );
      setState(() => _isBelowMinHint = false);
      return;
    }

    final clamped = RefreshConfig.clampValue(parsed, widget.config.unit);
    final wasClamped = clamped != parsed;
    final clampedText = clamped.toString();
    if (_intervalController.text != clampedText) {
      _intervalController.value = TextEditingValue(
        text: clampedText,
        selection: TextSelection.collapsed(offset: clampedText.length),
      );
    }

    setState(() {
      _isBelowMinHint =
          wasClamped && widget.config.unit == RefreshUnit.seconds;
    });

    if (!fromBlur || wasClamped || clamped != widget.config.intervalValue) {
      widget.onIntervalSubmitted(clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    final showMinBadge =
        _isBelowMinHint || widget.config.unit == RefreshUnit.seconds;

    final countdownLabel = widget.config.autoRefreshEnabled
        ? 'Next in ${RefreshControlBar.formatCountdown(widget.secondsUntilNextRefresh)}'
        : 'Auto-refresh paused';

    final lastUpdatedLabel =
        RefreshControlBar.formatLastUpdated(widget.lastUpdated);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < AppTheme.mobileBreakpoint;

                return Wrap(
                  spacing: isCompact ? 6 : 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    // Stepper + Numeric Input + Unit Selector + Min 10s hint
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildStepperGroup(colors),
                        _buildUnitSelector(colors),
                        if (showMinBadge)
                          Tooltip(
                            message:
                                'Minimum auto-refresh interval is 10 seconds',
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: _isBelowMinHint
                                    ? colors.preIpoBg
                                    : colors.surfaceSubtle,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _isBelowMinHint
                                      ? colors.preIpo
                                      : colors.border,
                                ),
                              ),
                              child: Text(
                                'Min 10s',
                                style: AppTheme.monoStyle(
                                  context,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _isBelowMinHint
                                      ? colors.preIpo
                                      : colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Quick Presets
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final preset in RefreshPreset.defaults)
                          _buildPresetChip(context, colors, preset),
                      ],
                    ),

                    // Action buttons + Live telemetry
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _buildPlayPauseButton(context, colors),
                        _buildManualRefreshButton(context, colors),
                        _buildTelemetryCluster(
                          context,
                          colors,
                          countdownLabel: countdownLabel,
                          lastUpdatedLabel: lastUpdatedLabel,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          // Always reserve exactly 2px so toggling isRefreshing causes ZERO layout shift.
          SizedBox(
            height: 2,
            child: widget.isRefreshing
                ? LinearProgressIndicator(
                    key: const Key('refresh_progress_bar'),
                    minHeight: 2,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildStepperGroup(IpoColors colors) {
    final isAtMin = widget.config.isAtMinimum;
    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _isBelowMinHint ? colors.preIpo : colors.border,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: const Key('refresh_decrement_btn'),
            tooltip: isAtMin
                ? 'Minimum interval (10s) reached'
                : 'Decrease refresh interval',
            onPressed: isAtMin ? null : widget.onDecrease,
            icon: const Icon(Icons.remove_rounded, size: 16),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            visualDensity: VisualDensity.compact,
            color: colors.textPrimary,
            disabledColor: colors.textSecondary.withValues(alpha: 0.35),
          ),
          Container(width: 1, height: 18, color: colors.border),
          Tooltip(
            message: 'Refresh interval (Min 10s)',
            child: SizedBox(
              width: 52,
              child: TextField(
                key: const Key('refresh_interval_input'),
                controller: _intervalController,
                focusNode: _intervalFocusNode,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                textInputAction: TextInputAction.done,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                style: AppTheme.monoStyle(
                  context,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                ),
                onChanged: _handleInputChanged,
                onSubmitted: (_) => _commitInput(fromBlur: false),
              ),
            ),
          ),
          Container(width: 1, height: 18, color: colors.border),
          IconButton(
            key: const Key('refresh_increment_btn'),
            tooltip: 'Increase refresh interval',
            onPressed: widget.onIncrease,
            icon: const Icon(Icons.add_rounded, size: 16),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            visualDensity: VisualDensity.compact,
            color: colors.textPrimary,
          ),
        ],
      ),
    );
  }

  Widget _buildUnitSelector(IpoColors colors) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<RefreshUnit>(
          key: const Key('refresh_unit_selector'),
          value: widget.config.unit,
          isDense: true,
          dropdownColor: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: colors.textSecondary,
          ),
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
          items: RefreshUnit.values
              .map(
                (unit) => DropdownMenuItem<RefreshUnit>(
                  value: unit,
                  child: Text(unit.displayLabel),
                ),
              )
              .toList(),
          onChanged: (unit) {
            if (unit != null) {
              widget.onUnitChanged(unit);
            }
          },
        ),
      ),
    );
  }

  Widget _buildPresetChip(
    BuildContext context,
    IpoColors colors,
    RefreshPreset preset,
  ) {
    final isSelected = preset.matches(widget.config);
    return InkWell(
      key: Key('preset_${preset.label}'),
      onTap: () => widget.onPresetSelected(preset),
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? colors.accentBg : colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
            width: isSelected ? 1.2 : 1,
          ),
        ),
        child: Text(
          preset.label,
          style: AppTheme.monoStyle(
            context,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? colors.accent : colors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildPlayPauseButton(BuildContext context, IpoColors colors) {
    final isEnabled = widget.config.autoRefreshEnabled;
    final fgColor = isEnabled ? colors.positive : colors.preIpo;
    final bgColor = isEnabled ? colors.positiveBg : colors.preIpoBg;

    return Tooltip(
      message: isEnabled ? 'Pause auto-refresh' : 'Resume auto-refresh',
      child: OutlinedButton.icon(
        key: const Key('refresh_play_pause_btn'),
        onPressed: widget.onToggleAutoRefresh,
        style: OutlinedButton.styleFrom(
          foregroundColor: fgColor,
          backgroundColor: bgColor,
          side: BorderSide(color: fgColor.withValues(alpha: 0.45)),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: const Size(0, 34),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        icon: Icon(
          isEnabled ? Icons.pause_rounded : Icons.play_arrow_rounded,
          size: 16,
        ),
        label: Text(
          isEnabled ? 'Auto' : 'Paused',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildManualRefreshButton(BuildContext context, IpoColors colors) {
    return FilledButton.tonalIcon(
      key: const Key('refresh_now_btn'),
      onPressed: widget.isRefreshing ? null : widget.onManualRefresh,
      style: FilledButton.styleFrom(
        foregroundColor: colors.accent,
        backgroundColor: colors.accentBg,
        disabledForegroundColor: colors.accent.withValues(alpha: 0.7),
        disabledBackgroundColor: colors.accentBg.withValues(alpha: 0.5),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        minimumSize: const Size(0, 34),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: colors.accent.withValues(alpha: 0.4)),
        ),
      ),
      icon: widget.isRefreshing
          ? SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.accent,
              ),
            )
          : const Icon(Icons.refresh_rounded, size: 16),
      label: const Text(
        'Refresh Now',
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildTelemetryCluster(
    BuildContext context,
    IpoColors colors, {
    required String countdownLabel,
    required String lastUpdatedLabel,
  }) {
    final isPaused = !widget.config.autoRefreshEnabled;
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isPaused ? Icons.timer_off_outlined : Icons.timer_outlined,
              size: 14,
              color: isPaused ? colors.preIpo : colors.accent,
            ),
            const SizedBox(width: 4),
            Text(
              countdownLabel,
              key: const Key('refresh_countdown_text'),
              style: AppTheme.monoStyle(
                context,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isPaused ? colors.preIpo : colors.textPrimary,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.schedule_rounded,
              size: 14,
              color: colors.textSecondary,
            ),
            const SizedBox(width: 4),
            Text(
              lastUpdatedLabel,
              key: const Key('last_updated_text'),
              style: AppTheme.monoStyle(
                context,
                fontSize: 12,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
