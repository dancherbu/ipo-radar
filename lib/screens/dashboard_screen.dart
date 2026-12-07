import 'dart:async';

import 'package:flutter/services.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/state/ipo_monitor_controller.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';
import 'package:ipo_radar_monitor/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Primary responsive dashboard for IPO Radar Monitor.
///
/// Keeps header actions, [RefreshControlBar], non-destructive error alerts, and
/// [SearchFilterBar] permanently pinned in the viewport while users browse
/// recently listed IPOs and the upcoming pre-IPO watchlist in tabbed or wide
/// split-screen layouts.
class DashboardScreen extends StatefulWidget {
  final IpoMonitorController controller;

  const DashboardScreen({
    super.key,
    required this.controller,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  static const double _splitBreakpoint = 900.0;

  late final TabController _tabController;
  bool _isSplitView = false;
  bool _recentCardView = false;
  bool _upcomingCardView = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleDownloadApk() async {
    final result = await widget.controller.downloadLatestApk();
    if (!mounted) return;

    var feedbackMessage = result.message;
    if (!result.startedDownload && result.resolvedUrl.isNotEmpty) {
      try {
        await Clipboard.setData(ClipboardData(text: result.resolvedUrl));
        if (!mounted) return;
        feedbackMessage = result.message.contains(result.resolvedUrl)
            ? '${result.message} (URL copied to clipboard)'
            : '${result.message} • Copied: ${result.resolvedUrl}';
      } catch (_) {
        feedbackMessage = result.message.contains(result.resolvedUrl)
            ? result.message
            : '${result.message} (${result.resolvedUrl})';
      }
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(feedbackMessage),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  void _openSettingsModal() {
    showSettingsModal(
      context,
      initialConfig: widget.controller.dataSourceConfig,
      onSave: (cfg) {
        unawaited(widget.controller.updateDataSourceConfig(cfg));
      },
      onTestConnection: (cfg) async {
        final result = await widget.controller.testConnection(cfg);
        return (success: result.success, message: result.message);
      },
      onDownloadApk: () {
        unawaited(_handleDownloadApk());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final colors = IpoColors.of(context);
        final controller = widget.controller;
        final recent = controller.filteredRecentIpos;
        final upcoming = controller.filteredUpcomingIpos;
        final isLive = controller.dataSourceConfig.isLiveActive;

        return LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth;
            final isMobile = maxWidth < AppTheme.mobileBreakpoint;
            final isWide = maxWidth >= _splitBreakpoint;

            return Scaffold(
              appBar: _buildAppBar(
                context,
                colors: colors,
                isMobile: isMobile,
                isWide: isWide,
                isLive: isLive,
              ),
              body: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Pinned Refresh Control Bar — always visible in viewport
                    RefreshControlBar(
                      config: controller.refreshConfig,
                      secondsUntilNextRefresh:
                          controller.secondsUntilNextRefresh,
                      lastUpdated: controller.lastUpdated,
                      isRefreshing: controller.isRefreshing,
                      onDecrease: () => unawaited(controller.stepDecrease()),
                      onIncrease: () => unawaited(controller.stepIncrease()),
                      onIntervalSubmitted: (value) =>
                          unawaited(controller.setIntervalValue(value)),
                      onUnitChanged: (unit) =>
                          unawaited(controller.setRefreshUnit(unit)),
                      onPresetSelected: (preset) =>
                          unawaited(controller.applyPreset(preset)),
                      onToggleAutoRefresh: () =>
                          unawaited(controller.toggleAutoRefresh()),
                      onManualRefresh: () => unawaited(controller.refreshNow()),
                    ),

                    // Non-destructive error banner (preserves loaded tables)
                    if (controller.errorMessage != null)
                      _ErrorBanner(
                        key: const Key('error_banner'),
                        message: controller.errorMessage!,
                        onRetry: () => unawaited(controller.refreshNow()),
                        onDismiss: controller.clearError,
                      ),

                    // Pinned Search & Sector Filter Bar
                    SearchFilterBar(
                      searchQuery: controller.searchQuery,
                      selectedSector: controller.selectedSector,
                      sectors: controller.availableSectors,
                      onSearchChanged: controller.setSearchQuery,
                      onSectorSelected: controller.setSelectedSector,
                    ),

                    // Responsive Main Content Area
                    Expanded(
                      child: _buildBodyContent(
                        context,
                        colors: colors,
                        isMobile: isMobile,
                        isWide: isWide,
                        recent: recent,
                        upcoming: upcoming,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context, {
    required IpoColors colors,
    required bool isMobile,
    required bool isWide,
    required bool isLive,
  }) {
    final controller = widget.controller;

    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: isMobile ? 58 : 56,
      titleSpacing: isMobile ? 12 : 16,
      title: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: colors.accentBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: colors.accent.withValues(alpha: 0.45),
              ),
            ),
            child: Icon(
              Icons.radar_rounded,
              color: colors.accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          if (isMobile)
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'IPO Radar Monitor',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  _SourceModeBadge(isLive: isLive, compact: true),
                ],
              ),
            )
          else
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      'IPO Radar Monitor',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _SourceModeBadge(isLive: isLive, compact: false),
                ],
              ),
            ),
        ],
      ),
      actions: [
        // Download Latest Android APK button
        if (isMobile)
          IconButton(
            key: const Key('header_download_apk_btn'),
            tooltip: 'Download Latest Android APK',
            onPressed: () => unawaited(_handleDownloadApk()),
            icon: Icon(
              Icons.android_rounded,
              color: colors.positive,
              size: 20,
            ),
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          )
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                label: 'Download Latest Android APK',
                button: true,
                child: Tooltip(
                  message: 'Download Latest Android APK',
                  child: OutlinedButton.icon(
                    key: const Key('header_download_apk_btn'),
                    onPressed: () => unawaited(_handleDownloadApk()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.positive,
                      backgroundColor: colors.positiveBg,
                      side: BorderSide(
                        color: colors.positive.withValues(alpha: 0.45),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.android_rounded, size: 16),
                    label: Text(
                      isWide ? 'Download APK' : 'APK',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Split / Tabbed Layout Toggle (shown on wide screens >= 900px)
        if (isWide)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Semantics(
                label: _isSplitView
                    ? 'Switch to Tabbed View'
                    : 'Switch to Split View',
                button: true,
                child: Tooltip(
                  message: _isSplitView
                      ? 'Switch to Tabbed View'
                      : 'Switch to Split View',
                  child: OutlinedButton.icon(
                    key: const Key('layout_split_toggle_btn'),
                    onPressed: () {
                      setState(() => _isSplitView = !_isSplitView);
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor:
                          _isSplitView ? colors.accent : colors.textPrimary,
                      backgroundColor: _isSplitView
                          ? colors.accentBg
                          : colors.surfaceSubtle,
                      side: BorderSide(
                        color: _isSplitView ? colors.accent : colors.border,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 34),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: Icon(
                      _isSplitView
                          ? Icons.tab_rounded
                          : Icons.view_column_rounded,
                      size: 16,
                    ),
                    label: Text(
                      _isSplitView ? 'Tabbed View' : 'Split View',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Dark / Light Theme Toggle
        IconButton(
          key: const Key('theme_toggle_btn'),
          tooltip: 'Toggle Light/Dark Mode',
          onPressed: () => unawaited(controller.toggleThemeMode()),
          icon: Icon(
            controller.isDarkMode
                ? Icons.light_mode_outlined
                : Icons.dark_mode_outlined,
            color: colors.textPrimary,
            size: 20,
          ),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),

        // Data Source & Settings Modal Button
        IconButton(
          key: const Key('settings_open_btn'),
          tooltip: 'Data Source & Settings',
          onPressed: _openSettingsModal,
          icon: Icon(
            Icons.settings_outlined,
            color: colors.textPrimary,
            size: 20,
          ),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
        ),
        SizedBox(width: isMobile ? 4 : 10),
      ],
    );
  }

  Widget _buildBodyContent(
    BuildContext context, {
    required IpoColors colors,
    required bool isMobile,
    required bool isWide,
    required List<RecentIpo> recent,
    required List<UpcomingIpo> upcoming,
  }) {
    final controller = widget.controller;

    if (controller.isInitialLoading && controller.snapshot == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: colors.accent),
            const SizedBox(height: 16),
            Text(
              'Loading IPO Radar feed...',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    if (isWide && _isSplitView) {
      return _buildSplitDashboard(
        context,
        colors: colors,
        recent: recent,
        upcoming: upcoming,
      );
    }

    return _buildTabbedDashboard(
      context,
      colors: colors,
      isMobile: isMobile,
      recent: recent,
      upcoming: upcoming,
    );
  }

  Widget _buildTabbedDashboard(
    BuildContext context, {
    required IpoColors colors,
    required bool isMobile,
    required List<RecentIpo> recent,
    required List<UpcomingIpo> upcoming,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            border: Border(bottom: BorderSide(color: colors.border)),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: false,
            indicatorColor: colors.accent,
            indicatorWeight: 2.5,
            labelColor: colors.accent,
            unselectedLabelColor: colors.textSecondary,
            dividerColor: Colors.transparent,
            labelPadding: EdgeInsets.symmetric(horizontal: isMobile ? 8 : 16),
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              Tab(
                key: const Key('tab_recent'),
                height: 44,
                child: _TabLabel(
                  icon: Icons.trending_up_rounded,
                  text: 'Recently Listed (${recent.length})',
                  showIcon: !isMobile,
                ),
              ),
              Tab(
                key: const Key('tab_upcoming'),
                height: 44,
                child: _TabLabel(
                  icon: Icons.upcoming_rounded,
                  text: 'Upcoming Watchlist (${upcoming.length})',
                  showIcon: !isMobile,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              RecentIpoView(
                ipos: recent,
                isMobile: isMobile,
                useCardView: _recentCardView,
                onToggleCardView: () {
                  setState(() => _recentCardView = !_recentCardView);
                },
                onRefresh: widget.controller.refreshNow,
              ),
              UpcomingIpoView(
                ipos: upcoming,
                isMobile: isMobile,
                useCardView: _upcomingCardView,
                onToggleCardView: () {
                  setState(() => _upcomingCardView = !_upcomingCardView);
                },
                onRefresh: widget.controller.refreshNow,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSplitDashboard(
    BuildContext context, {
    required IpoColors colors,
    required List<RecentIpo> recent,
    required List<UpcomingIpo> upcoming,
  }) {
    return Row(
      key: const Key('split_dashboard_view'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 58,
          child: _SplitPane(
            icon: Icons.trending_up_rounded,
            title: 'Recently Listed IPOs',
            count: recent.length,
            accentColor: colors.accent,
            badgeBgColor: colors.accentBg,
            child: RecentIpoView(
              ipos: recent,
              isMobile: false,
              useCardView: false,
              onRefresh: widget.controller.refreshNow,
            ),
          ),
        ),
        VerticalDivider(width: 1, thickness: 1, color: colors.border),
        Expanded(
          flex: 42,
          child: _SplitPane(
            icon: Icons.upcoming_rounded,
            title: 'Upcoming Watchlist',
            count: upcoming.length,
            accentColor: colors.preIpo,
            badgeBgColor: colors.preIpoBg,
            child: UpcomingIpoView(
              ipos: upcoming,
              isMobile: false,
              useCardView: false,
              onRefresh: widget.controller.refreshNow,
            ),
          ),
        ),
      ],
    );
  }
}

class _SourceModeBadge extends StatelessWidget {
  final bool isLive;
  final bool compact;

  const _SourceModeBadge({
    required this.isLive,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    final fg = isLive ? colors.positive : colors.preIpo;
    final bg = isLive ? colors.positiveBg : colors.preIpoBg;
    final label = isLive ? 'Live API' : 'Demo / Seed';

    return Semantics(
      label: 'Data source: $label',
      child: Container(
        key: const Key('source_mode_badge'),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 6 : 8,
          vertical: compact ? 1.5 : 3,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: fg.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: fg,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.monoStyle(
                  context,
                  fontSize: compact ? 10.5 : 11.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  const _ErrorBanner({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.negativeBg,
        border: Border(
          bottom: BorderSide(color: colors.negative.withValues(alpha: 0.5)),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 520;
          final actionButtons = Wrap(
            spacing: 4,
            runSpacing: 4,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const Key('error_banner_retry_btn'),
                onPressed: onRetry,
                style: TextButton.styleFrom(
                  foregroundColor: colors.negative,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text(
                  'Retry',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                key: const Key('error_banner_dismiss_btn'),
                onPressed: onDismiss,
                style: TextButton.styleFrom(
                  foregroundColor: colors.textSecondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Dismiss',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );

          final messageRow = Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: colors.negative,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: colors.negative,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                messageRow,
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: actionButtons,
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: messageRow),
              const SizedBox(width: 12),
              actionButtons,
            ],
          );
        },
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool showIcon;

  const _TabLabel({
    required this.icon,
    required this.text,
    required this.showIcon,
  });

  @override
  Widget build(BuildContext context) {
    if (!showIcon) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _SplitPane extends StatelessWidget {
  final IconData icon;
  final String title;
  final int count;
  final Color accentColor;
  final Color badgeBgColor;
  final Widget child;

  const _SplitPane({
    required this.icon,
    required this.title,
    required this.count,
    required this.accentColor,
    required this.badgeBgColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            border: Border(bottom: BorderSide(color: colors.border)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  '$count',
                  style: AppTheme.monoStyle(
                    context,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}
