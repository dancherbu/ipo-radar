import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:ipo_radar_monitor/models/models.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';

/// Displays completed IPOs in an exact 6-column financial table on desktop/web
/// and supports switching between a compact 6-column table and stacked Card View
/// on mobile viewports.
class RecentIpoView extends StatefulWidget {
  /// Exact 6-column header order required across Web and Android.
  static const List<String> columnHeaders = <String>[
    'Company (Ticker)',
    'IPO Date',
    'Recent Price / Return',
    'Current Best Product',
    'IPO Price',
    'Sector',
  ];

  final List<RecentIpo> ipos;
  final bool isMobile;
  final bool useCardView;
  final VoidCallback? onToggleCardView;
  final Future<void> Function() onRefresh;
  final String? emptyMessage;

  const RecentIpoView({
    super.key,
    required this.ipos,
    required this.isMobile,
    required this.useCardView,
    this.onToggleCardView,
    required this.onRefresh,
    this.emptyMessage,
  });

  static final NumberFormat _currencyFormatter = NumberFormat.currency(
    symbol: r'$',
    decimalDigits: 2,
  );
  static final DateFormat _dateFormatter = DateFormat('yyyy-MM-dd');

  /// Formats a USD share price cleanly with two decimals.
  static String formatPrice(double price) => _currencyFormatter.format(price);

  /// Formats an IPO date as `YYYY-MM-DD`.
  static String formatDate(DateTime date) =>
      _dateFormatter.format(date.toUtc());

  /// Formats return percentage with explicit sign (`+48.4%`, `-11.2%`, `0.0%`).
  static String formatReturnPercent(double value) {
    if (value.isNaN || value.isInfinite || value == 0) {
      return '0.0%';
    }
    if (value > 0) {
      return '+${value.toStringAsFixed(1)}%';
    }
    return '${value.toStringAsFixed(1)}%';
  }

  @override
  State<RecentIpoView> createState() => _RecentIpoViewState();
}

class _RecentIpoViewState extends State<RecentIpoView> {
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
              '$count Recent ${count == 1 ? 'IPO' : 'IPOs'}',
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
          _ViewModeToggle(
            key: const Key('recent_view_toggle'),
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
            Icons.radar_rounded,
            size: 44,
            color: colors.textSecondary.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            widget.emptyMessage ?? 'No recent IPOs match your current filters.',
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
            constraints.maxWidth > 920 ? constraints.maxWidth - 24 : 920.0;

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
                      key: const Key('recent_ipo_table'),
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
                            RecentIpoView.columnHeaders[0],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            RecentIpoView.columnHeaders[1],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            RecentIpoView.columnHeaders[2],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            RecentIpoView.columnHeaders[3],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            RecentIpoView.columnHeaders[4],
                            style: headerStyle,
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            RecentIpoView.columnHeaders[5],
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
                            // 1. Company (Ticker)
                            DataCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 220,
                                ),
                                child: Text(
                                  ipo.companyWithTicker,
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
                            // 2. IPO Date
                            DataCell(
                              Text(
                                RecentIpoView.formatDate(ipo.ipoDate),
                                style: AppTheme.monoStyle(
                                  context,
                                  fontSize: 12.5,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                            // 3. Recent Price / Return (MUST remain 3rd column)
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    RecentIpoView.formatPrice(ipo.recentPrice),
                                    style: AppTheme.monoStyle(
                                      context,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _ReturnBadge(
                                    ticker: ipo.ticker,
                                    returnPercent: ipo.returnPercent,
                                  ),
                                ],
                              ),
                            ),
                            // 4. Current Best Product
                            DataCell(
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 290,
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
                            // 5. IPO Price
                            DataCell(
                              Text(
                                RecentIpoView.formatPrice(ipo.ipoPrice),
                                style: AppTheme.monoStyle(
                                  context,
                                  fontSize: 12.5,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                            // 6. Sector
                            DataCell(_SectorPill(label: ipo.sector)),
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
        key: const Key('recent_ipo_cards'),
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
                  // Top row: Company (Ticker) + Recent Price / Return
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          ipo.companyWithTicker,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            RecentIpoView.formatPrice(ipo.recentPrice),
                            style: AppTheme.monoStyle(
                              context,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          _ReturnBadge(
                            ticker: ipo.ticker,
                            returnPercent: ipo.returnPercent,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // IPO Date + IPO Price + Sector pill
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 13,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            RecentIpoView.formatDate(ipo.ipoDate),
                            style: AppTheme.monoStyle(
                              context,
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        'IPO: ${RecentIpoView.formatPrice(ipo.ipoPrice)}',
                        style: AppTheme.monoStyle(
                          context,
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                      ),
                      _SectorPill(label: ipo.sector),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(color: colors.border, height: 1),
                  const SizedBox(height: 8),

                  // Current Best Product immediately visible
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

class _ReturnBadge extends StatelessWidget {
  final String ticker;
  final double returnPercent;

  const _ReturnBadge({
    required this.ticker,
    required this.returnPercent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    final isPositive = returnPercent > 0;
    final isNegative = returnPercent < 0;

    final fgColor = isPositive
        ? colors.positive
        : (isNegative ? colors.negative : colors.neutral);
    final bgColor = isPositive
        ? colors.positiveBg
        : (isNegative ? colors.negativeBg : colors.neutralBg);

    return Container(
      key: Key('return_badge_$ticker'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: fgColor.withValues(alpha: 0.4)),
      ),
      child: Text(
        RecentIpoView.formatReturnPercent(returnPercent),
        style: AppTheme.monoStyle(
          context,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: fgColor,
        ),
      ),
    );
  }
}

class _SectorPill extends StatelessWidget {
  final String label;

  const _SectorPill({required this.label});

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

class _ViewModeToggle extends StatelessWidget {
  final bool useCardView;
  final VoidCallback? onToggle;

  const _ViewModeToggle({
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
