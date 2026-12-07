/// Represents a company that has completed its Initial Public Offering.
class RecentIpo {
  final String company;
  final String ticker;
  final DateTime ipoDate;
  final double recentPrice;
  final double ipoPrice;
  final String currentBestProduct;
  final String sector;

  /// Optional override populated only when an external live API payload
  /// explicitly provides a pre-computed return percentage.
  final double? explicitReturnPercent;

  const RecentIpo({
    required this.company,
    required this.ticker,
    required this.ipoDate,
    required this.recentPrice,
    required this.ipoPrice,
    required this.currentBestProduct,
    required this.sector,
    this.explicitReturnPercent,
  });

  /// Return percentage since IPO price.
  ///
  /// Uses [explicitReturnPercent] only if supplied; otherwise computes from
  /// first principles: `((recentPrice - ipoPrice) / ipoPrice) * 100.0`.
  double get returnPercent {
    if (explicitReturnPercent != null) {
      return explicitReturnPercent!;
    }
    if (ipoPrice <= 0) {
      return 0.0;
    }
    return ((recentPrice - ipoPrice) / ipoPrice) * 100.0;
  }

  /// Display label combining company name and ticker symbol.
  String get companyWithTicker => '$company ($ticker)';

  /// Calendar date normalized to midnight UTC for deterministic sorting.
  DateTime get normalizedIpoDate =>
      DateTime.utc(ipoDate.year, ipoDate.month, ipoDate.day);

  /// Strict default comparator:
  /// 1. Normalized calendar IPO date DESCENDING (newest first).
  /// 2. [returnPercent] DESCENDING (highest return first).
  /// 3. Company name case-insensitive ASCENDING (deterministic tie-breaker).
  static int compareDefault(RecentIpo a, RecentIpo b) {
    final dateCompare = b.normalizedIpoDate.compareTo(a.normalizedIpoDate);
    if (dateCompare != 0) {
      return dateCompare;
    }

    final returnCompare = b.returnPercent.compareTo(a.returnPercent);
    if (returnCompare != 0) {
      return returnCompare;
    }

    final companyCompare =
        a.company.toLowerCase().compareTo(b.company.toLowerCase());
    if (companyCompare != 0) {
      return companyCompare;
    }

    return a.ticker.toLowerCase().compareTo(b.ticker.toLowerCase());
  }

  /// Returns a new list sorted with [compareDefault] without mutating [items].
  static List<RecentIpo> sortDefault(Iterable<RecentIpo> items) {
    final sorted = List<RecentIpo>.of(items);
    sorted.sort(compareDefault);
    return sorted;
  }

  /// Parses either snake_case or camelCase JSON payloads.
  factory RecentIpo.fromJson(Map<String, dynamic> json) {
    final rawDate = json['ipo_date'] ?? json['ipoDate'];
    final parsedDate = _parseDate(rawDate);

    final rawExplicitReturn = json['return_percent'] ??
        json['returnPercent'] ??
        json['explicit_return_percent'] ??
        json['explicitReturnPercent'];

    return RecentIpo(
      company: _readString(json['company']),
      ticker: _readString(json['ticker']),
      ipoDate: parsedDate,
      recentPrice:
          _parseDouble(json['recent_price'] ?? json['recentPrice']) ?? 0.0,
      ipoPrice: _parseDouble(json['ipo_price'] ?? json['ipoPrice']) ?? 0.0,
      currentBestProduct: _readString(
        json['current_best_product'] ?? json['currentBestProduct'],
      ),
      sector: _readString(json['sector']),
      explicitReturnPercent: _parseDouble(rawExplicitReturn),
    );
  }

  /// Serializes to canonical snake_case JSON.
  ///
  /// Omits `return_percent` unless [explicitReturnPercent] was explicitly set
  /// so round-tripping preserves first-principles calculation.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'company': company,
      'ticker': ticker,
      'ipo_date': ipoDate.toIso8601String(),
      'recent_price': recentPrice,
      'ipo_price': ipoPrice,
      'current_best_product': currentBestProduct,
      'sector': sector,
      if (explicitReturnPercent != null)
        'return_percent': explicitReturnPercent,
    };
  }

  RecentIpo copyWith({
    String? company,
    String? ticker,
    DateTime? ipoDate,
    double? recentPrice,
    double? ipoPrice,
    String? currentBestProduct,
    String? sector,
    double? explicitReturnPercent,
    bool clearExplicitReturnPercent = false,
  }) {
    return RecentIpo(
      company: company ?? this.company,
      ticker: ticker ?? this.ticker,
      ipoDate: ipoDate ?? this.ipoDate,
      recentPrice: recentPrice ?? this.recentPrice,
      ipoPrice: ipoPrice ?? this.ipoPrice,
      currentBestProduct: currentBestProduct ?? this.currentBestProduct,
      sector: sector ?? this.sector,
      explicitReturnPercent: clearExplicitReturnPercent
          ? null
          : (explicitReturnPercent ?? this.explicitReturnPercent),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RecentIpo &&
        other.company == company &&
        other.ticker == ticker &&
        other.ipoDate == ipoDate &&
        other.recentPrice == recentPrice &&
        other.ipoPrice == ipoPrice &&
        other.currentBestProduct == currentBestProduct &&
        other.sector == sector &&
        other.explicitReturnPercent == explicitReturnPercent;
  }

  @override
  int get hashCode => Object.hash(
        company,
        ticker,
        ipoDate,
        recentPrice,
        ipoPrice,
        currentBestProduct,
        sector,
        explicitReturnPercent,
      );

  @override
  String toString() {
    return 'RecentIpo(company: $company, ticker: $ticker, '
        'ipoDate: ${ipoDate.toIso8601String()}, recentPrice: $recentPrice, '
        'ipoPrice: $ipoPrice, returnPercent: ${returnPercent.toStringAsFixed(2)}%, '
        'sector: $sector)';
  }

  static String _readString(dynamic value) {
    if (value == null) return '';
    return value.toString().trim();
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) {
      final cleaned = value.trim().replaceAll(RegExp(r'[\$,%\s]'), '');
      if (cleaned.isEmpty) return null;
      return double.tryParse(cleaned);
    }
    return null;
  }

  static DateTime _parseDate(dynamic value) {
    if (value is DateTime) return value;
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.parse(value.trim());
    }
    throw FormatException('Invalid or missing ipo_date: $value');
  }
}
