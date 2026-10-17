import 'dart:convert';

/// Extracts UTR / reference IDs and builds dedup fingerprints from receipt OCR text.
class ReceiptUidExtractor {
  static final _utrPatterns = [
    RegExp(r'(?:utr|upi\s*ref(?:erence)?(?:\s*no)?)[:\s#-]*([A-Za-z0-9]{8,})',
        caseSensitive: false),
    RegExp(r'(?:txn(?:\s*id)?|transaction\s*id|ref(?:erence)?(?:\s*no)?)[:\s#-]*([A-Za-z0-9]{8,})',
        caseSensitive: false),
    RegExp(r'\b([0-9]{12,20})\b'),
  ];

  /// Time before date — PhonePe: "02:57 pm on 21 Jun 2026",
  /// Paytm: "04:56 AM, 03 Aug 2026".
  static final _timeOnDatePattern = RegExp(
    r'(\d{1,2}):(\d{2})\s*(am|pm)\s*(?:on\s+|,\s*)(\d{1,2})\s+'
    r'(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*\s+(\d{4})',
    caseSensitive: false,
  );

  static final _dateTimePatterns = [
    RegExp(
      r'(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[\s,]+(\d{4})(?:[\s,]+(\d{1,2}):(\d{2})(?:\s*(AM|PM|am|pm))?)?',
      caseSensitive: false,
    ),
    RegExp(
      r'(\d{1,2})(?:st|nd|rd|th)?\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)[a-z]*[\s,]+(\d{2,4})(?:[\s,]+(\d{1,2}):(\d{2})(?:\s*(AM|PM|am|pm))?)?',
      caseSensitive: false,
    ),
    RegExp(
      r'(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})(?:[\s,]+(\d{1,2}):(\d{2})(?:\s*(AM|PM|am|pm))?)?',
    ),
  ];

  static String? extractTransactionUid(String text) {
    for (final pattern in _utrPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final uid = match.group(1)?.trim();
        if (uid != null && uid.length >= 8 && !_looksLikePhone(uid)) {
          return uid.toUpperCase();
        }
      }
    }
    return null;
  }

  static DateTime? extractTransactionDateTime(String text) {
    final timeOnDate = _timeOnDatePattern.firstMatch(text);
    if (timeOnDate != null) {
      try {
        var hour = int.parse(timeOnDate.group(1)!);
        final minute = int.parse(timeOnDate.group(2)!);
        final ampm = timeOnDate.group(3)!.toLowerCase();
        final day = int.parse(timeOnDate.group(4)!);
        final month = _monthIndex(timeOnDate.group(5)!);
        final year = int.parse(timeOnDate.group(6)!);
        if (ampm == 'pm' && hour < 12) hour += 12;
        if (ampm == 'am' && hour == 12) hour = 0;
        return DateTime(year, month, day, hour, minute);
      } catch (_) {
        // fall through to other patterns
      }
    }

    for (final pattern in _dateTimePatterns) {
      final match = pattern.firstMatch(text);
      if (match == null) continue;

      try {
        if (pattern.pattern.contains('Jan')) {
          final day = int.parse(match.group(1)!);
          final month = _monthIndex(match.group(2)!);
          var year = int.parse(match.group(3)!);
          if (year < 100) year += 2000;
          var hour = match.group(4) != null ? int.parse(match.group(4)!) : 12;
          final minute = match.group(5) != null ? int.parse(match.group(5)!) : 0;
          final ampm = match.group(6)?.toLowerCase();
          if (ampm == 'pm' && hour < 12) hour += 12;
          if (ampm == 'am' && hour == 12) hour = 0;
          return DateTime(year, month, day, hour, minute);
        } else {
          final p1 = int.parse(match.group(1)!);
          final p2 = int.parse(match.group(2)!);
          var year = int.parse(match.group(3)!);
          if (year < 100) year += 2000;
          final day = p1 <= 12 ? p2 : p1;
          final month = p1 <= 12 ? p1 : p2;
          var hour = match.group(4) != null ? int.parse(match.group(4)!) : 12;
          final minute = match.group(5) != null ? int.parse(match.group(5)!) : 0;
          final ampm = match.group(6)?.toLowerCase();
          if (ampm == 'pm' && hour < 12) hour += 12;
          if (ampm == 'am' && hour == 12) hour = 0;
          return DateTime(year, month, day, hour, minute);
        }
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  static String buildFingerprint({
    required double amount,
    required String type,
    String? merchant,
    String? transactionUid,
    DateTime? transactionAt,
  }) {
    if (transactionUid != null && transactionUid.isNotEmpty) {
      return 'uid:$transactionUid';
    }
    final parts = [
      type,
      amount.toStringAsFixed(2),
      (merchant ?? '').toLowerCase().trim(),
      transactionAt?.toIso8601String() ?? '',
    ];
    return 'fp:${base64Url.encode(utf8.encode(parts.join('|')))}';
  }

  static bool _looksLikePhone(String value) {
    return RegExp(r'^\d{10}$').hasMatch(value);
  }

  static int _monthIndex(String token) {
    const months = [
      'jan', 'feb', 'mar', 'apr', 'may', 'jun',
      'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
    ];
    final lower = token.toLowerCase().substring(0, 3);
    return months.indexOf(lower) + 1;
  }
}
