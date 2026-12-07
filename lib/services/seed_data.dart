import 'package:ipo_radar_monitor/models/models.dart';

/// Illustrative late-2026 demo/seed dataset for IPO Radar Monitor.
///
/// Clearly flagged via `isDemoData: true` and [sourceLabel] (`'Demo / Seed Data'`)
/// so users always know when demo figures are active instead of a live API feed.
/// Every [RecentIpo] omits `explicitReturnPercent` so return percentages are
/// strictly computed from first principles (`((recentPrice - ipoPrice) / ipoPrice) * 100`).
abstract final class SeedData {
  static const String sourceLabel = 'Demo / Seed Data';

  /// Primary filter sectors always displayed in deterministic order.
  static const List<String> defaultSectors = <String>[
    'All',
    'Generative AI',
    'Biotech',
    'Defense Tech',
    'AI Infrastructure',
    'Cybersecurity',
  ];

  /// Intentionally unsorted raw recent IPO entries so [IpoSnapshot] and
  /// [RecentIpo.sortDefault] demonstrably enforce date-DESC / return-DESC order,
  /// including same-date tie-breakers (2026-11-18 and 2026-10-22).
  static final List<RecentIpo> _rawRecentIpos = <RecentIpo>[
    // Same IPO date as Anthropic (2026-11-18), lower return (+40.00% vs +65.29%)
    // Placed BEFORE Anthropic in raw list to prove tie-breaker sorts Anthropic first.
    RecentIpo(
      company: 'Cerebras Systems',
      ticker: 'CBRS',
      ipoDate: DateTime.utc(2026, 11, 18),
      recentPrice: 61.60,
      ipoPrice: 44.00,
      currentBestProduct: 'CS-4 Wafer-Scale AI Inference Cluster',
      sector: 'AI Infrastructure',
    ),
    RecentIpo(
      company: 'Anthropic',
      ticker: 'ANT',
      ipoDate: DateTime.utc(2026, 11, 18),
      recentPrice: 112.40,
      ipoPrice: 68.00,
      currentBestProduct: 'Claude 4.5 Enterprise & Agentic Suite',
      sector: 'Generative AI',
    ),
    RecentIpo(
      company: 'Shield AI',
      ticker: 'SHLD',
      ipoDate: DateTime.utc(2026, 11, 5),
      recentPrice: 51.30,
      ipoPrice: 36.00,
      currentBestProduct: 'Hivemind Autonomous Tactical Pilot',
      sector: 'Defense Tech',
    ),
    // Same IPO date as Windward Bio (2026-10-22), negative return (-16.00%)
    // Placed BEFORE Windward Bio (+43.00%) to prove tie-breaker sorts Windward Bio first.
    RecentIpo(
      company: 'Lycia Therapeutics',
      ticker: 'LYCA',
      ipoDate: DateTime.utc(2026, 10, 22),
      recentPrice: 15.96,
      ipoPrice: 19.00,
      currentBestProduct: 'LYTAC Extracellular Protein Degrader Platform',
      sector: 'Biotech',
    ),
    RecentIpo(
      company: 'Windward Bio',
      ticker: 'WWB',
      ipoDate: DateTime.utc(2026, 10, 22),
      recentPrice: 31.46,
      ipoPrice: 22.00,
      currentBestProduct: 'WIN378 Long-Acting TSLP Monoclonal Antibody',
      sector: 'Biotech',
    ),
    RecentIpo(
      company: 'Armis',
      ticker: 'ARMS',
      ipoDate: DateTime.utc(2026, 10, 14),
      recentPrice: 55.02,
      ipoPrice: 42.00,
      currentBestProduct: 'Armis Centrix Cyber Exposure Platform',
      sector: 'Cybersecurity',
    ),
    // Negative return (-13.00%)
    RecentIpo(
      company: 'City Therapeutics',
      ticker: 'CTY',
      ipoDate: DateTime.utc(2026, 10, 2),
      recentPrice: 20.88,
      ipoPrice: 24.00,
      currentBestProduct: 'Next-Gen RNAi Hepatic & Extra-Hepatic Pipeline',
      sector: 'Biotech',
    ),
    RecentIpo(
      company: 'Amaero',
      ticker: 'AMRO',
      ipoDate: DateTime.utc(2026, 9, 17),
      recentPrice: 21.17,
      ipoPrice: 14.50,
      currentBestProduct: 'C103 & Titanium Refractory Alloy AM Powder',
      sector: 'Defense Tech',
    ),
    RecentIpo(
      company: 'Iambic',
      ticker: 'IAM',
      ipoDate: DateTime.utc(2026, 9, 3),
      recentPrice: 27.60,
      ipoPrice: 20.00,
      currentBestProduct: 'IAM1363 AI-Designed HER2 Oncology Inhibitor',
      sector: 'Biotech',
    ),
    // Negative return (-8.00%)
    RecentIpo(
      company: 'Vanta',
      ticker: 'VNTA',
      ipoDate: DateTime.utc(2026, 8, 20),
      recentPrice: 34.96,
      ipoPrice: 38.00,
      currentBestProduct: 'Vanta Autonomous Trust & Compliance Cloud',
      sector: 'Cybersecurity',
    ),
  ];

  static const List<UpcomingIpo> _rawUpcomingIpos = <UpcomingIpo>[
    UpcomingIpo(
      company: 'OpenAI',
      expectedWindow: 'Q1 2027',
      valuationOrFilingSize: r'$157B Est. Valuation',
      currentBestProduct: 'GPT-5 & Enterprise Agent Platform',
      sector: 'Generative AI',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Databricks',
      expectedWindow: 'Q1 2027',
      valuationOrFilingSize: r'$62B Est. Valuation',
      currentBestProduct: 'Data Intelligence Lakehouse & Mosaic AI',
      sector: 'AI Infrastructure',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Anduril',
      expectedWindow: 'H1 2027',
      valuationOrFilingSize: r'$28B Est. Valuation',
      currentBestProduct: 'Lattice Autonomous Defense OS & Arsenal-1',
      sector: 'Defense Tech',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Canva',
      expectedWindow: 'Q4 2026 / Q1 2027',
      valuationOrFilingSize: r'$32B Est. Valuation',
      currentBestProduct: 'Canva Visual Suite & Magic Studio AI',
      sector: 'Generative AI',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Lambda',
      expectedWindow: 'Q2 2027',
      valuationOrFilingSize: r'$1.5B Est. Filing',
      currentBestProduct: '1-Click GPU Cloud & Supercluster Inference',
      sector: 'AI Infrastructure',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Coalition',
      expectedWindow: 'H1 2027',
      valuationOrFilingSize: r'$5.0B Est. Valuation',
      currentBestProduct: 'Active Cyber Insurance & Risk Telemetry',
      sector: 'Cybersecurity',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Xaira Therapeutics',
      expectedWindow: 'H2 2027',
      valuationOrFilingSize: r'$1.2B Est. Filing',
      currentBestProduct: 'RFdiffusion De Novo Biologics Engine',
      sector: 'Biotech',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
    UpcomingIpo(
      company: 'Abnormal Security',
      expectedWindow: 'Q1 2027',
      valuationOrFilingSize: r'$5.1B Est. Valuation',
      currentBestProduct: 'Behavioral AI Cloud Email Security',
      sector: 'Cybersecurity',
      statusLabel: UpcomingIpo.defaultStatusLabel,
    ),
  ];

  /// Returns a freshly sorted list of late-2026 demo recent IPOs.
  static List<RecentIpo> recentIpos() => RecentIpo.sortDefault(_rawRecentIpos);

  /// Returns an unmodifiable list of late-2026 demo upcoming IPOs.
  static List<UpcomingIpo> upcomingIpos() =>
      List<UpcomingIpo>.unmodifiable(_rawUpcomingIpos);

  /// Builds a complete demo [IpoSnapshot] sorted via [RecentIpo.sortDefault].
  static IpoSnapshot createSnapshot({DateTime? fetchedAt}) {
    return IpoSnapshot(
      recentIpos: _rawRecentIpos,
      upcomingIpos: _rawUpcomingIpos,
      fetchedAt: (fetchedAt ?? DateTime.now()).toUtc(),
      sourceLabel: sourceLabel,
      isDemoData: true,
    );
  }
}
