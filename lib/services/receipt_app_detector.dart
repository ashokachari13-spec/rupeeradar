import 'receipt_app_kind.dart';

class ReceiptAppDetector {
  static ReceiptAppKind detect(String text) {
    final lower = text.toLowerCase();
    final compact = lower.replaceAll(RegExp(r'[^a-z0-9]'), '');

    var paytmScore = 0;
    var phonePeScore = 0;
    var gpayScore = 0;
    var bhimScore = 0;

    if (lower.contains('paytm') || compact.contains('paytm')) paytmScore += 4;
    if (RegExp(r'pay\s*t\s*m', caseSensitive: false).hasMatch(lower)) paytmScore += 3;
    if (RegExp(r'paid\s+successfully', caseSensitive: false).hasMatch(lower)) {
      paytmScore += 3;
    }
    if (RegExp(r'upi\s+ref\s+no|upi_ref', caseSensitive: false).hasMatch(lower)) {
      paytmScore += 4;
    }
    if (RegExp(r'rupees\s+.+\s+only', caseSensitive: false).hasMatch(lower)) {
      paytmScore += 2;
    }
    if (lower.contains('upi_pay')) paytmScore += 2;

    if (lower.contains('phonepe') || lower.contains('phone pe')) phonePeScore += 4;
    if (RegExp(r'transaction\s+successful', caseSensitive: false).hasMatch(lower)) {
      phonePeScore += 3;
    }
    if (RegExp(r'phonepe\s+transaction\s+id', caseSensitive: false).hasMatch(lower)) {
      phonePeScore += 5;
    }
    if (RegExp(r'^paid\s+to\b', multiLine: true, caseSensitive: false).hasMatch(lower) &&
        !RegExp(r'paid\s+successfully', caseSensitive: false).hasMatch(lower)) {
      phonePeScore += 1;
    }

    if (lower.contains('google pay') ||
        lower.contains('g pay') ||
        compact.contains('gpay') ||
        RegExp(r'\bg\s+pay\b', caseSensitive: false).hasMatch(lower)) {
      gpayScore += 4;
    }
    if (RegExp(r'google\s+transaction\s+id', caseSensitive: false).hasMatch(lower)) {
      gpayScore += 5;
    }
    if (RegExp(r'upi\s+transaction\s+id', caseSensitive: false).hasMatch(lower) &&
        (lower.contains('google') || lower.contains('g pay') || lower.contains('completed'))) {
      gpayScore += 3;
    }
    if (RegExp(r'\bcompleted\b', caseSensitive: false).hasMatch(lower) &&
        RegExp(r'\bfrom\b', caseSensitive: false).hasMatch(lower)) {
      gpayScore += 2;
    }

    if (lower.contains('bhim') || compact.contains('bhim')) bhimScore += 5;
    if (RegExp(r'banking\s+name', caseSensitive: false).hasMatch(lower)) {
      bhimScore += 4;
    }
    if (RegExp(r'paid\s+to\s+\w', caseSensitive: false).hasMatch(lower) &&
        RegExp(r'banking\s+name|powered\s+by\s+upi', caseSensitive: false).hasMatch(lower)) {
      bhimScore += 3;
    }

    final scores = {
      ReceiptAppKind.paytm: paytmScore,
      ReceiptAppKind.phonePe: phonePeScore,
      ReceiptAppKind.googlePay: gpayScore,
      ReceiptAppKind.bhim: bhimScore,
    };

    final best = scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
    if (best.value < 3) return ReceiptAppKind.unknown;
    return best.key;
  }
}
