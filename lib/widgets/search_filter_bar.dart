import 'package:material_ui/material_ui.dart';
import 'package:ipo_radar_monitor/theme/app_theme.dart';

/// Responsive search field paired with horizontally scrollable sector filter chips.
class SearchFilterBar extends StatefulWidget {
  final String searchQuery;
  final String selectedSector;
  final List<String> sectors;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onSectorSelected;
  final String hintText;

  const SearchFilterBar({
    super.key,
    required this.searchQuery,
    required this.selectedSector,
    required this.sectors,
    required this.onSearchChanged,
    required this.onSectorSelected,
    this.hintText = 'Search company, ticker, or product...',
  });

  @override
  State<SearchFilterBar> createState() => _SearchFilterBarState();
}

class _SearchFilterBarState extends State<SearchFilterBar> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.searchQuery);
  }

  @override
  void didUpdateWidget(covariant SearchFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.searchQuery != widget.searchQuery &&
        _controller.text != widget.searchQuery) {
      _controller.value = TextEditingValue(
        text: widget.searchQuery,
        selection: TextSelection.collapsed(offset: widget.searchQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _resolvedSectors {
    final seen = <String>{};
    final result = <String>[];
    if (!widget.sectors.contains('All')) {
      seen.add('All');
      result.add('All');
    }
    for (final raw in widget.sectors) {
      final sector = raw.trim();
      if (sector.isNotEmpty && seen.add(sector)) {
        result.add(sector);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final colors = IpoColors.of(context);
    final sectors = _resolvedSectors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.terminalBg,
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 820;

          final searchField = _buildSearchField(colors);
          final sectorChips = _buildSectorChips(colors, sectors);

          if (isWide) {
            return Row(
              children: [
                SizedBox(width: 320, child: searchField),
                const SizedBox(width: 12),
                Expanded(child: sectorChips),
              ],
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchField,
              const SizedBox(height: 8),
              sectorChips,
            ],
          );
        },
      ),
    );
  }

  Widget _buildSearchField(IpoColors colors) {
    final hasQuery = _controller.text.isNotEmpty;
    return TextField(
      key: const Key('search_input'),
      controller: _controller,
      onChanged: (value) {
        setState(() {});
        widget.onSearchChanged(value);
      },
      style: TextStyle(color: colors.textPrimary, fontSize: 13.5),
      decoration: InputDecoration(
        hintText: widget.hintText,
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 18,
          color: colors.textSecondary,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 38,
          minHeight: 38,
        ),
        suffixIcon: hasQuery
            ? IconButton(
                key: const Key('search_clear_btn'),
                tooltip: 'Clear search',
                onPressed: () {
                  _controller.clear();
                  setState(() {});
                  widget.onSearchChanged('');
                },
                icon: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: colors.textSecondary,
                ),
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                padding: EdgeInsets.zero,
              )
            : null,
      ),
    );
  }

  Widget _buildSectorChips(IpoColors colors, List<String> sectors) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: sectors.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final sector = sectors[index];
          final isSelected = widget.selectedSector == sector;
          return ChoiceChip(
            key: Key('sector_chip_$sector'),
            label: Text(sector),
            selected: isSelected,
            showCheckmark: false,
            onSelected: (_) => widget.onSectorSelected(sector),
            backgroundColor: colors.surfaceElevated,
            selectedColor: colors.accentBg,
            side: BorderSide(
              color: isSelected ? colors.accent : colors.border,
              width: isSelected ? 1.2 : 1,
            ),
            labelStyle: TextStyle(
              color: isSelected ? colors.accent : colors.textSecondary,
              fontSize: 12.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }
}
