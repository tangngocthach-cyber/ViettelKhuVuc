/// Conversions are offline. Labels distinguish decimal prefixes (GB) from
/// binary prefixes (GiB), and megabits from megabytes per second.
class UnitGroup {
  const UnitGroup(this.name, this.factors);
  final String name;
  final Map<String, double> factors;

  double? convert(double value, String from, String to) {
    final a = factors[from];
    final b = factors[to];
    if (!value.isFinite || a == null || b == null) return null;
    return exchange(value, a, b);
  }
}

const unitGroups = [
  UnitGroup('Chiều dài', {
    'Mét (m)': 1,
    'Ki-lô-mét (km)': 1000,
    'Cen-ti-mét (cm)': 0.01,
    'Mi-li-mét (mm)': 0.001,
    'Dặm (mile)': 1609.344,
    'Feet (ft)': 0.3048,
    'Inch (in)': 0.0254,
  }),
  UnitGroup('Khối lượng', {
    'Ki-lô-gam (kg)': 1,
    'Gam (g)': 0.001,
    'Tấn': 1000,
    'Pound (lb)': 0.45359237,
    'Ounce (oz)': 0.028349523125,
  }),
  UnitGroup('Thể tích', {
    'Lít (l)': 1,
    'Mi-li-lít (ml)': 0.001,
    'Mét khối (m³)': 1000,
    'Gallon (Mỹ)': 3.785411784,
  }),
  UnitGroup('Diện tích', {
    'Mét vuông (m²)': 1,
    'Héc-ta (ha)': 10000,
    'Ki-lô-mét vuông (km²)': 1000000,
    'Sào Bắc Bộ (360m²)': 360,
    'Công (1.000m²)': 1000,
  }),
  UnitGroup('Tốc độ mạng', {
    'Mbps': 1,
    'MB/s': 8,
    'Kbps': 0.001,
    'Gbps': 1000,
    'GB/s': 8000,
  }),
  UnitGroup('Dung lượng', {
    'GB': 1000000000,
    'MB': 1000000,
    'KB': 1000,
    'Byte': 1,
    'Bit': 0.125,
    'TB': 1000000000000,
    'MiB': 1048576,
    'GiB': 1073741824,
  }),
  UnitGroup('Thời gian', {
    'Giờ': 3600,
    'Phút': 60,
    'Giây': 1,
    'Ngày': 86400,
    'Tuần': 604800,
  }),
  UnitGroup('Vận tốc', {
    'km/h': 1,
    'm/s': 3.6,
    'Dặm/giờ': 1.609344,
  }),
];

/// Editable examples inherited from the offline tool, never market quotes.
const sampleRates = {
  'VND': '1',
  'USD': '26200',
  'EUR': '27400',
  'JPY': '168',
  'KRW': '18',
  'CNY': '3600',
};

double? exchange(double value, double fromRate, double toRate) {
  if (!value.isFinite || !fromRate.isFinite || !toRate.isFinite ||
      fromRate <= 0 || toRate <= 0) {
    return null;
  }
  final result = value * (fromRate / toRate);
  return result.isFinite && (value == 0 || result != 0) ? result : null;
}

/// Accept a decimal comma or point, without inferring thousands separators.
double? parseMeasure(String text) {
  final raw = text.trim().replaceAll(',', '.');
  if (!RegExp(r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)$').hasMatch(raw)) return null;
  final value = double.tryParse(raw);
  return value != null && value.isFinite ? value : null;
}

/// Whole đồng amounts. A single decimal must never silently turn into 0 đồng.
int? parseDong(String text) {
  final raw = text.trim();
  if (!RegExp(r'^(?:\d+|\d{1,3}(?:\.\d{3})+)$').hasMatch(raw)) return null;
  final digits = raw.replaceAll('.', '');
  if (digits.length > 14) return null;
  return int.tryParse(digits);
}

/// Parse a percentage as integer basis points to avoid floating point ties.
int? parsePercent(String text) {
  final raw = text.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,3}(?:\.\d{1,2})?$').hasMatch(raw)) return null;
  final parts = raw.split('.');
  final fraction = parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0'));
  final value = int.parse(parts.first) * 100 + fraction;
  return value <= 10000 ? value : null;
}

class VatBreakdown {
  const VatBreakdown._(this.discount, this.net, this.vat, this.total);
  final int discount;
  final int net;
  final int vat;
  final int total;

  /// Round the discount and tax separately to full đồng. For prices that
  /// include tax, obtain the pre-tax price and balance the tax to the total.
  static VatBreakdown? calculate({
    required int? price,
    required int? discountBps,
    required int? vatBps,
    required bool inclusive,
  }) {
    if (price == null || price < 0 || price > 99999999999999 ||
        discountBps == null || discountBps < 0 || discountBps > 10000 ||
        vatBps == null || vatBps < 0 || vatBps > 10000) {
      return null;
    }
    final discount = (price * discountBps + 5000) ~/ 10000;
    final after = price - discount;
    if (inclusive) {
      final divisor = 10000 + vatBps;
      final net = (after * 10000 + divisor ~/ 2) ~/ divisor;
      return VatBreakdown._(discount, net, after - net, after);
    }
    final vat = (after * vatBps + 5000) ~/ 10000;
    return VatBreakdown._(discount, after, vat, after + vat);
  }
}
