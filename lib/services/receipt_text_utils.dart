import 'ocr_line_extractor.dart';

/// Shared OCR text cleanup and field helpers for receipt parsing.
class ReceiptTextUtils {
  static String normalize(String text) {
    var result = text;
    result = result.replaceAll(RegExp(r'[₹₹]'), '₹');
    result = result.replaceAll(RegExp(r'\bR\s*[s5]\.?\b', caseSensitive: false), 'Rs');
    result = result.replaceAll(RegExp(r'\bINR\b', caseSensitive: false), 'Rs');
    // Common OCR misreads of ₹
    result = result.replaceAllMapped(
      RegExp(r'^[?\#\*£€&7|]\s*([\d,]+(?:\.\d{1,2})?)', multiLine: true),
      (m) => '₹ ${m.group(1)}',
    );
    result = result.replaceAllMapped(
      RegExp(r'(?<![A-Za-z])[Rr][s5]\.?\s*([\d,]+(?:\.\d{1,2})?)'),
      (m) => '₹ ${m.group(1)}',
    );
    result = result.replaceAll(RegExp(r'[?#&]\s*(\d)'), r'₹ $1');
    result = result.replaceAllMapped(
      RegExp(r'₹\s*([OIl]+)(?=\b|\s)', caseSensitive: false),
      (_) => '₹ ',
    );
    result = result.replaceAllMapped(
      RegExp(r'\b(\d+)[OIl]+(?:[OIl0-9]*)\b', caseSensitive: false),
      (m) => m.group(0)!.replaceAll(RegExp(r'[OIl]', caseSensitive: false), '0'),
    );
    result = result.replaceAllMapped(
      RegExp(r'₹\s*(\d)[OIl](\d*)'),
      (m) => '₹ ${m.group(1)}0${m.group(2)}',
    );
    return result.trim();
  }

  static List<OcrLine> normalizeLines(OcrDocument document) {
    return document.lines
        .map(
          (l) => OcrLine(
            text: normalize(l.text),
            height: l.height,
            top: l.top,
            lineIndex: l.lineIndex,
          ),
        )
        .where((l) => l.text.trim().isNotEmpty)
        .toList();
  }

  static final rejectLinePattern = RegExp(
    r'utr\b|upi\s*ref|ref(?:erence)?\s*(?:no|#|id)?|txn\s*id|transaction\s*id|'
    r'phonepe\s+transaction\s+id|google\s+transaction\s+id|upi\s+transaction\s+id|'
    r'\+91|\b\d{10,}\b|\b\d{1,2}[:/]\d{2}[:/]\d{2,4}\b|'
    r'\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)\b|'
    r'vpa\s*[:@]|upi\s*id\s*[:@]|@(?:ybl|paytm|oksbi|axl|ibl|upi|ptyes|ptsbi)|'
    r'xxxx|rupees\s+.+\s+only|debited\s+from|banking\s+name|transfer\s+details|'
    r'powered\s+by|message|from:\s|google\s+pay|state\s+bank',
    caseSensitive: false,
  );

  static bool isRejectLine(String line) => rejectLinePattern.hasMatch(line);

  static bool isBareReferenceNumber(String line) {
    final compact = line.replaceAll(RegExp(r'[\s,.-]'), '');
    return RegExp(r'^\d{8,}$').hasMatch(compact);
  }

  static final amountWithCurrency = RegExp(
    r'(?:₹|rs\.?|inr)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );

  static final amountBeforeCurrency = RegExp(
    r'([\d,]+(?:\.\d{1,2})?)\s*(?:₹|rs\.?|inr)',
    caseSensitive: false,
  );

  static final soloAmountLine = RegExp(
    r'^(?:₹|rs\.?|inr)?\s*([\d,]+(?:\.\d{1,2})?)\s*(?:/\-|₹|rs\.?|inr)?$',
    caseSensitive: false,
  );

  static double? parseAmount(String? raw) {
    if (raw == null) return null;
    final cleaned = raw.replaceAll(',', '').replaceAll(RegExp(r'[OIl]'), '0');
    final value = double.tryParse(cleaned);
    if (value == null || value < 0.01 || value > 10000000) return null;
    if (value == 2024 || value == 2025 || value == 2026) return null;
    return value;
  }

  static double? amountFromLine(String line) {
    final trimmed = line.trim();
    if (isBareReferenceNumber(trimmed)) return null;

    for (final pattern in [amountWithCurrency, amountBeforeCurrency]) {
      final match = pattern.firstMatch(trimmed);
      if (match != null) {
        final value = parseAmount(match.group(1));
        if (value != null) return value;
      }
    }
    final solo = soloAmountLine.firstMatch(trimmed);
    if (solo != null) {
      final value = parseAmount(solo.group(1));
      // Solo numbers with 4+ digits without currency are usually reference IDs.
      if (value != null && value >= 1000 && !amountWithCurrency.hasMatch(trimmed)) {
        return null;
      }
      return value;
    }
    return null;
  }

  static double? amountNearLabel(
    List<OcrLine> lines,
    RegExp label, {
    int searchLines = 4,
  }) {
    for (var i = 0; i < lines.length; i++) {
      if (!label.hasMatch(lines[i].text)) continue;
      for (var j = i; j < (i + searchLines).clamp(0, lines.length); j++) {
        final amount = amountFromLine(lines[j].text);
        if (amount != null) return amount;
      }
    }
    return null;
  }

  static double? pickLargestFontAmount(
    List<OcrLine> lines, {
    bool Function(OcrLine line)? allowLine,
    bool requireCurrency = false,
  }) {
    if (lines.isEmpty) return null;

    final maxHeight = lines.map((l) => l.height).reduce((a, b) => a > b ? a : b);
    double? bestAmount;
    var bestScore = -1.0;

    for (final line in lines) {
      if (allowLine != null && !allowLine(line)) continue;
      if (isRejectLine(line.text)) continue;
      if (isBareReferenceNumber(line.text)) continue;

      final hasCurrency = amountWithCurrency.hasMatch(line.text) ||
          amountBeforeCurrency.hasMatch(line.text);
      if (requireCurrency && !hasCurrency) continue;

      final amount = amountFromLine(line.text);
      if (amount == null) continue;

      var score = 0.0;
      if (maxHeight > 0) {
        score += (line.height / maxHeight) * 40;
      }
      if (hasCurrency) score += 30;
      if (RegExp(r'^\d{8,}$').hasMatch(line.text.replaceAll(RegExp(r'[\s,.]'), ''))) {
        score -= 100;
      }
      if (score > bestScore) {
        bestScore = score;
        bestAmount = amount;
      }
    }
    return bestAmount;
  }

  static String? lineAfterLabel(List<OcrLine> lines, RegExp label) {
    for (var i = 0; i < lines.length; i++) {
      if (label.hasMatch(lines[i].text)) {
        final inline = label.firstMatch(lines[i].text);
        final captured = inline != null && inline.groupCount > 0
            ? inline.group(1)?.trim()
            : null;
        if (captured != null && captured.length >= 2) return captured;

        if (i + 1 < lines.length) {
          final next = lines[i + 1].text.trim();
          if (next.length >= 2 &&
              !isRejectLine(next) &&
              !isBareReferenceNumber(next) &&
              amountFromLine(next) == null) {
            return next;
          }
        }
      }
    }
    return null;
  }

  static String? firstMatch(String text, RegExp pattern, {int group = 1}) {
    final match = pattern.firstMatch(text);
    return match?.group(group)?.trim();
  }
}
