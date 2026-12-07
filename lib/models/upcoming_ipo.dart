/// Represents a private company preparing for an upcoming IPO.
class UpcomingIpo {
  static const String defaultStatusLabel = 'Pre-IPO';

  final String company;
  final String expectedWindow;
  final String valuationOrFilingSize;
  final String currentBestProduct;
  final String sector;
  final String statusLabel;

  const UpcomingIpo({
    required this.company,
    required this.expectedWindow,
    required this.valuationOrFilingSize,
    required this.currentBestProduct,
    required this.sector,
    this.statusLabel = defaultStatusLabel,
  });

  /// Combined pre-IPO status and valuation/filing size summary.
  String get preIpoDisplay => '$statusLabel · $valuationOrFilingSize';

  /// Parses either snake_case or camelCase JSON payloads, including common
  /// valuation/filing size aliases.
  factory UpcomingIpo.fromJson(Map<String, dynamic> json) {
    final rawStatus = _readString(json['status_label'] ?? json['statusLabel']);
    final valuation = _readString(
      json['valuation_or_filing_size'] ??
          json['valuationOrFilingSize'] ??
          json['valuation'] ??
          json['filing_size'] ??
          json['filingSize'],
    );

    return UpcomingIpo(
      company: _readString(json['company']),
      expectedWindow: _readString(
        json['expected_window'] ?? json['expectedWindow'],
      ),
      valuationOrFilingSize: valuation,
      currentBestProduct: _readString(
        json['current_best_product'] ?? json['currentBestProduct'],
      ),
      sector: _readString(json['sector']),
      statusLabel: rawStatus.isEmpty ? defaultStatusLabel : rawStatus,
    );
  }

  /// Serializes to canonical snake_case JSON.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'company': company,
      'expected_window': expectedWindow,
      'valuation_or_filing_size': valuationOrFilingSize,
      'current_best_product': currentBestProduct,
      'sector': sector,
      'status_label': statusLabel,
    };
  }

  UpcomingIpo copyWith({
    String? company,
    String? expectedWindow,
    String? valuationOrFilingSize,
    String? currentBestProduct,
    String? sector,
    String? statusLabel,
  }) {
    return UpcomingIpo(
      company: company ?? this.company,
      expectedWindow: expectedWindow ?? this.expectedWindow,
      valuationOrFilingSize:
          valuationOrFilingSize ?? this.valuationOrFilingSize,
      currentBestProduct: currentBestProduct ?? this.currentBestProduct,
      sector: sector ?? this.sector,
      statusLabel: statusLabel ?? this.statusLabel,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UpcomingIpo &&
        other.company == company &&
        other.expectedWindow == expectedWindow &&
        other.valuationOrFilingSize == valuationOrFilingSize &&
        other.currentBestProduct == currentBestProduct &&
        other.sector == sector &&
        other.statusLabel == statusLabel;
  }

  @override
  int get hashCode => Object.hash(
        company,
        expectedWindow,
        valuationOrFilingSize,
        currentBestProduct,
        sector,
        statusLabel,
      );

  @override
  String toString() {
    return 'UpcomingIpo(company: $company, expectedWindow: $expectedWindow, '
        'preIpoDisplay: $preIpoDisplay, sector: $sector)';
  }

  static String _readString(dynamic value) {
    if (value == null) return '';
    return value.toString().trim();
  }
}
