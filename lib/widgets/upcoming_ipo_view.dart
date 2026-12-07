import 'package:material_ui/material_ui.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';

/// Displays upcoming pre-IPO companies in an exact 5-column financial table on
/// desktop/web and supports switching between a compact 5-column table and
/// stacked Card View on mobile viewports.
class UpcomingIpoView extends StatefulWidget {
  /// Exact 5-column header order required across Web and Android.
  static const List<String> columnHeaders = <String>[
    'Company',
    'Expected Window',
    'Recent Price / Return',
    'Current Best Product',
    'Sector',
  ];

  final List<UpcomingIpo> ipos;
  final bool isMobile;
  final bool useCardView;
  final VoidCallback? onToggleCardView;
  final Future<void> Function() onRefresh;
  final String? emptyMessage;

  const UpcomingIpoView({
    super.key,
    required this.ipos,
    required this.isMobile,
    required this.useCardView,
    this.onToggleCardView,
    required this.onRefresh,
    this.emptyMessage,
  });

  @override
  State<UpcomingIpoView> createState() => _UpcomingIpoViewState();
}

class _UpcomingIpoViewState extends State<UpcomingIpoView> {
  late final ScrollController _verticalController;
  late final ScrollController _horizontalController;

  @override
  void initState() {
    super.initState();
    _verticalController = ScrollController();
    _horizontalController = ScrollController();
  }

  @override
  void dispose() {
    _verticalController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.isMobile) _buildMobileHeader(context, colors),
        Expanded(
          child: widget.ipos.isEmpty
              ? _buildEmptyState(context, colors)
              : (widget.isMobile && widget.useCardView)
                  ? _buildCardList(context, colors)
                  : _buildTableView(context, colors),
        ),
      ],
    );
  }

  Widget _buildMobileHeader(BuildContext context, IpoColors colors) {
    final count = widget.ipos.length;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colors.terminalBg,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$count Upcoming ${count == 1 ? 'IPO' : 'IPOs'}',
              style: AppTheme.monoStyle(
                context,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          _UpcomingViewModeToggle(
            key: const Key('upcoming_view_toggle'),
            useCardView: widget.useCardView,
            onToggle: widget.onToggleCardView,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, IpoColors colors) {
    return RefreshIndicator(
      color: colors.accent,
      onRefresh: widget.onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 48),
          Icon(
            Icons.upcoming_rounded,
            size: 44,
            color: colors.textSecondary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            widget.emptyMessage ??
                'No upcoming IPOs match your current filters.',
            textAlign: TextAlign.center,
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

  Widget _buildTableView(BuildContext context, IpoColors colors) {
    final headerStyle = TextStyle(
      color: colors.textSecondary,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.3,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final minTableWidth =
            constraints.maxWidth > 860 ? constraints.maxWidth - 24 : 860.0;

        return RefreshIndicator(
          color: colors.accent,
          onRefresh: widget.onRefresh,
          child: SingleChildScrollView(
            controller: _verticalController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            child: Container(
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Scrollbar(
                controller: _horizontalController,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _horizontalController,
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: minTableWidth),
                    child: DataTable(
                      key: const Key('upcoming_ipo_table'),
                      headingRowHeight: 44,
                      dataRowMinHeight: 54,
                      dataRowMaxHeight: 74,
                      horizontalMargin: 16,
                      columnSpacing: widget.isMobile ? 16 : 24,
                      headingRowColor: WidgetStatePropertyAll<Color>(
                        colors.tableHeaderBg,
                      ),
                      columns: <DataColumn>[
                        DataColumn(
                          label: Text(
                            UpcomingIpoView.columnHeaders[0],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            UpcomingIpoView.columnHeaders[1],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            UpcomingIpoView.columnHeaders[2],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            UpcomingIpoView.columnHeaders[3],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            UpcomingIpoView.columnHeaders[4],
                            style: headerStyle,
                          ),
                        ),
                      ],
                      rows: List<DataRow>.generate(widget.ipos.length, (index) {
                        final ipo = widget.ipos[index];
                        final rowBg = index.isOdd
                            ? colors.tableRowAltBg
                            : colors.surfaceElevated;

                        return DataRow(
                          color: WidgetStateProperty.resolveWith<Color?>((
                            states,
                          ) {
                            if (states.contains(WidgetState.hovered)) {
                              return colors.accentBg.withValues(alpha: 0.35);
                            }
                            return rowBg;
                          }),
                          cells: <DataCell>[
                            // 1. Company
                            DataCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 210,
                                ),
                                child: Text(
                                  ipo.company,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            // 2. Expected Window
                            DataCell(
                              Text(
                                ipo.expectedWindow,
                                style: AppTheme.monoStyle(
                                  context,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.accent,
                                ),
                              ),
                            ),
                            // 3. Recent Price / Return (Pre-IPO badge + valuation/filing size)
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _PreIpoBadge(
                                    company: ipo.company,
                                    label: ipo.statusLabel,
                                  ),
                                  if (ipo.valuationOrFilingSize.isNotEmpty) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      ipo.valuationOrFilingSize,
                                      style: AppTheme.monoStyle(
                                        context,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            // 4. Current Best Product
                            DataCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 300,
                                ),
                                child: Text(
                                  ipo.currentBestProduct,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 13,
                                    height: 1.3,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            // 5. Sector
                            DataCell(_UpcomingSectorPill(label: ipo.sector)),
                          ],
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCardList(BuildContext context, IpoColors colors) {
    return RefreshIndicator(
      color: colors.accent,
      onRefresh: widget.onRefresh,
      child: ListView.separated(
        key: const Key('upcoming_ipo_cards'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: widget.ipos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final ipo = widget.ipos[index];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: Company + Pre-IPO badge + valuation
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          ipo.company,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _PreIpoBadge(
                              company: ipo.company,
                              label: ipo.statusLabel,
                            ),
                            if (ipo.valuationOrFilingSize.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                ipo.valuationOrFilingSize,
                                textAlign: TextAlign.end,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.monoStyle(
                                  context,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Expected Window + Sector pill
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.event_available_rounded,
                            size: 14,
                            color: colors.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            ipo.expectedWindow,
                            style: AppTheme.monoStyle(
                              context,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.accent,
                            ),
                          ),
                        ],
                      ),
                      _UpcomingSectorPill(label: ipo.sector),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(color: colors.border, height: 1),
                  const SizedBox(height: 8),

                  Text(
                    'Current Best Product',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    ipo.currentBestProduct,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 13.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PreIpoBadge extends StatelessWidget {
  final String company;
  final String label;

  const _PreIpoBadge({
    required this.company,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    return Container(
      key: Key('pre_ipo_badge_$company'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.preIpoBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.preIpo.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: AppTheme.monoStyle(
          context,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: colors.preIpo,
        ),
      ),
    );
  }
}

class _UpcomingSectorPill extends StatelessWidget {
  final String label;

  const _UpcomingSectorPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.surfaceSubtle,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _UpcomingViewModeToggle extends StatelessWidget {
  final bool useCardView;
  final VoidCallback? onToggle;

  const _UpcomingViewModeToggle({
    super.key,
    required this.useCardView,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    return Semantics(
      container: true,
      button: true,
      label: useCardView ? 'Switch to Table view' : 'Switch to Card view',
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _segment(
                colors,
                icon: Icons.table_chart_outlined,
                label: 'Table',
                active: !useCardView,
              ),
              _segment(
                colors,
                icon: Icons.view_agenda_outlined,
                label: 'Cards',
                active: useCardView,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _segment(
    IpoColors colors, {
    required IconData icon,
    required String label,
    required bool active,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: active ? colors.accentBg : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: active ? colors.accent : colors.textSecondary,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? colors.accent : colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
