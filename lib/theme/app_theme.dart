import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for IPO Radar Monitor's financial terminal aesthetic.
@immutable
class IpoColors extends ThemeExtension<IpoColors> {
  final Color terminalBg;
  final Color surfaceElevated;
  final Color surfaceSubtle;
  final Color border;
  final Color accent;
  final Color accentBg;
  final Color positive;
  final Color positiveBg;
  final Color negative;
  final Color negativeBg;
  final Color preIpo;
  final Color preIpoBg;
  final Color neutral;
  final Color neutralBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color tableHeaderBg;
  final Color tableRowAltBg;

  const IpoColors({
    required this.terminalBg,
    required this.surfaceElevated,
    required this.surfaceSubtle,
    required this.border,
    required this.accent,
    required this.accentBg,
    required this.positive,
    required this.positiveBg,
    required this.negative,
    required this.negativeBg,
    required this.preIpo,
    required this.preIpoBg,
    required this.neutral,
    required this.neutralBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.tableHeaderBg,
    required this.tableRowAltBg,
  });

  /// High-contrast dark mode financial terminal color palette.
  static const IpoColors dark = IpoColors(
    terminalBg: Color(0xFF0B0F17),
    surfaceElevated: Color(0xFF121826),
    surfaceSubtle: Color(0xFF182032),
    border: Color(0xFF1F2A3C),
    accent: Color(0xFF38BDF8),
    accentBg: Color(0x2638BDF8),
    positive: Color(0xFF10B981),
    positiveBg: Color(0x2610B981),
    negative: Color(0xFFF43F5E),
    negativeBg: Color(0x26F43F5E),
    preIpo: Color(0xFFF59E0B),
    preIpoBg: Color(0x26F59E0B),
    neutral: Color(0xFF94A3B8),
    neutralBg: Color(0x2494A3B8),
    textPrimary: Color(0xFFF1F5F9),
    textSecondary: Color(0xFF94A3B8),
    tableHeaderBg: Color(0xFF151D2E),
    tableRowAltBg: Color(0xFF0F1522),
  );

  /// Clean, high-contrast light mode financial color palette.
  static const IpoColors light = IpoColors(
    terminalBg: Color(0xFFF8FAFC),
    surfaceElevated: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    accent: Color(0xFF0284C7),
    accentBg: Color(0x1A0284C7),
    positive: Color(0xFF047857),
    positiveBg: Color(0x1A047857),
    negative: Color(0xFFBE123C),
    negativeBg: Color(0x1ABE123C),
    preIpo: Color(0xFFB45309),
    preIpoBg: Color(0x1FB45309),
    neutral: Color(0xFF475569),
    neutralBg: Color(0x1A475569),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    tableHeaderBg: Color(0xFFF1F5F9),
    tableRowAltBg: Color(0xFFF8FAFC),
  );

  /// Retrieves [IpoColors] from the active [ThemeData], falling back cleanly
  /// based on theme brightness if the extension is not explicitly registered.
  static IpoColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<IpoColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  IpoColors copyWith({
    Color? terminalBg,
    Color? surfaceElevated,
    Color? surfaceSubtle,
    Color? border,
    Color? accent,
    Color? accentBg,
    Color? positive,
    Color? positiveBg,
    Color? negative,
    Color? negativeBg,
    Color? preIpo,
    Color? preIpoBg,
    Color? neutral,
    Color? neutralBg,
    Color? textPrimary,
    Color? textSecondary,
    Color? tableHeaderBg,
    Color? tableRowAltBg,
  }) {
    return IpoColors(
      terminalBg: terminalBg ?? this.terminalBg,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceSubtle: surfaceSubtle ?? this.surfaceSubtle,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      accentBg: accentBg ?? this.accentBg,
      positive: positive ?? this.positive,
      positiveBg: positiveBg ?? this.positiveBg,
      negative: negative ?? this.negative,
      negativeBg: negativeBg ?? this.negativeBg,
      preIpo: preIpo ?? this.preIpo,
      preIpoBg: preIpoBg ?? this.preIpoBg,
      neutral: neutral ?? this.neutral,
      neutralBg: neutralBg ?? this.neutralBg,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      tableHeaderBg: tableHeaderBg ?? this.tableHeaderBg,
      tableRowAltBg: tableRowAltBg ?? this.tableRowAltBg,
    );
  }

  @override
  IpoColors lerp(covariant ThemeExtension<IpoColors>? other, double t) {
    if (other is! IpoColors) return this;
    return IpoColors(
      terminalBg: Color.lerp(terminalBg, other.terminalBg, t) ?? terminalBg,
      surfaceElevated:
          Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
              surfaceElevated,
      surfaceSubtle:
          Color.lerp(surfaceSubtle, other.surfaceSubtle, t) ?? surfaceSubtle,
      border: Color.lerp(border, other.border, t) ?? border,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentBg: Color.lerp(accentBg, other.accentBg, t) ?? accentBg,
      positive: Color.lerp(positive, other.positive, t) ?? positive,
      positiveBg: Color.lerp(positiveBg, other.positiveBg, t) ?? positiveBg,
      negative: Color.lerp(negative, other.negative, t) ?? negative,
      negativeBg: Color.lerp(negativeBg, other.negativeBg, t) ?? negativeBg,
      preIpo: Color.lerp(preIpo, other.preIpo, t) ?? preIpo,
      preIpoBg: Color.lerp(preIpoBg, other.preIpoBg, t) ?? preIpoBg,
      neutral: Color.lerp(neutral, other.neutral, t) ?? neutral,
      neutralBg: Color.lerp(neutralBg, other.neutralBg, t) ?? neutralBg,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      tableHeaderBg:
          Color.lerp(tableHeaderBg, other.tableHeaderBg, t) ?? tableHeaderBg,
      tableRowAltBg:
          Color.lerp(tableRowAltBg, other.tableRowAltBg, t) ?? tableRowAltBg,
    );
  }
}

/// Material 3 Dark and Light financial themes plus tabular typography helpers.
class AppTheme {
  const AppTheme._();

  static const double mobileBreakpoint = 600.0;

  /// Applies [FontFeature.tabularFigures] so live prices, percentages, and
  /// countdown timers stay vertically aligned without horizontal jitter.
  static TextStyle tabularNumericStyle(
    TextStyle? base, {
    Color? color,
    FontWeight? fontWeight,
    double? fontSize,
    double? letterSpacing,
  }) {
    final effective = base ?? const TextStyle();
    final existingFeatures = effective.fontFeatures ?? const <FontFeature>[];
    final hasTabular = existingFeatures.contains(
      const FontFeature.tabularFigures(),
    );
    return effective.copyWith(
      color: color ?? effective.color,
      fontWeight: fontWeight ?? effective.fontWeight,
      fontSize: fontSize ?? effective.fontSize,
      letterSpacing: letterSpacing ?? effective.letterSpacing,
      fontFeatures: hasTabular
          ? existingFeatures
          : <FontFeature>[
              ...existingFeatures,
              const FontFeature.tabularFigures(),
            ],
    );
  }

  /// Terminal monospace style with tabular figures for tickers, dates, and
  /// financial figures.
  static TextStyle monoStyle(
    BuildContext context, {
    Color? color,
    FontWeight? fontWeight,
    double? fontSize,
    double? letterSpacing,
  }) {
    final colors = IpoColors.of(context);
    return TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: const <String>[
        'RobotoMono',
        'SF Mono',
        'Consolas',
        'monospace',
      ],
      color: color ?? colors.textPrimary,
      fontWeight: fontWeight ?? FontWeight.w500,
      fontSize: fontSize ?? 13,
      letterSpacing: letterSpacing ?? 0.1,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
    );
  }

  /// High-contrast Dark Mode financial terminal theme.
  static ThemeData get darkTheme => _buildTheme(
        brightness: Brightness.dark,
        colors: IpoColors.dark,
      );

  /// Clean, high-contrast Light Mode financial theme.
  static ThemeData get lightTheme => _buildTheme(
        brightness: Brightness.light,
        colors: IpoColors.light,
      );

  static ThemeData _buildTheme({
    required Brightness brightness,
    required IpoColors colors,
  }) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: isDark ? const Color(0xFF06131F) : Colors.white,
      secondary: colors.positive,
      onSecondary: isDark ? const Color(0xFF041A12) : Colors.white,
      tertiary: colors.preIpo,
      onTertiary: isDark ? const Color(0xFF1F1302) : Colors.white,
      error: colors.negative,
      onError: Colors.white,
      surface: colors.surfaceElevated,
      onSurface: colors.textPrimary,
      surfaceContainerHighest: colors.surfaceSubtle,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.border,
      outlineVariant: colors.border.withValues(alpha: 0.7),
    );

    final baseTextTheme = (isDark
            ? ThemeData.dark(useMaterial3: true)
            : ThemeData.light(useMaterial3: true))
        .textTheme
        .apply(
          bodyColor: colors.textPrimary,
          displayColor: colors.textPrimary,
        );

    final textTheme = baseTextTheme.copyWith(
      bodyMedium: tabularNumericStyle(baseTextTheme.bodyMedium),
      bodySmall: tabularNumericStyle(
        baseTextTheme.bodySmall,
        color: colors.textSecondary,
      ),
      labelMedium: tabularNumericStyle(
        baseTextTheme.labelMedium,
        fontWeight: FontWeight.w600,
      ),
      labelSmall: tabularNumericStyle(
        baseTextTheme.labelSmall,
        color: colors.textSecondary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.terminalBg,
      canvasColor: colors.surfaceElevated,
      textTheme: textTheme,
      extensions: <ThemeExtension<dynamic>>[colors],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surfaceElevated,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(bottom: BorderSide(color: colors.border)),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: colors.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceSubtle,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 10,
        ),
        hintStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
        labelStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.negative),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: colors.negative, width: 1.5),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surfaceSubtle,
        selectedColor: colors.accentBg,
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        labelStyle: TextStyle(
          color: colors.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: TextStyle(
          color: colors.accent,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        checkmarkColor: colors.accent,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll<Color>(colors.tableHeaderBg),
        dataRowColor: WidgetStateProperty.resolveWith<Color?>((states) {
          if (states.contains(WidgetState.hovered)) {
            return colors.accentBg.withValues(alpha: 0.4);
          }
          return colors.surfaceElevated;
        }),
        dividerThickness: 1,
        headingTextStyle: TextStyle(
          color: colors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.35,
        ),
        dataTextStyle: tabularNumericStyle(
          TextStyle(
            color: colors.textPrimary,
            fontSize: 13,
          ),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbVisibility: const WidgetStatePropertyAll<bool>(true),
        thickness: const WidgetStatePropertyAll<double>(6),
        radius: const Radius.circular(4),
        thumbColor: WidgetStatePropertyAll<Color>(
          colors.textSecondary.withValues(alpha: 0.45),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          side: BorderSide(color: colors.border),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: colors.border),
        ),
        textStyle: const TextStyle(color: Colors.white, fontSize: 12),
      ),
    );
  }
}
