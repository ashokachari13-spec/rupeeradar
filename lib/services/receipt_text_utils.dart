import 'ocr_line_extractor.dart';

/// Shared OCR text cleanup and field helpers for receipt parsing.
class ReceiptTextUtils {
  /// ₹ misread as a single letter glued to digits: F90, T4, z250.
  static final _letterThenAmount = RegExp(r'^[A-Za-z]([\d,]+(?:\.\d{1,2})?)$');

  /// ₹ misread as a symbol glued to digits: ?206, #500.
  static final _symbolThenAmount = RegExp(r'^[?\#\*£€&|.\-]([\d,]+(?:\.\d{1,2})?)$');

  static final _standaloneRsLine = RegExp(r'^[Rr][s5]\.?\s*$');

  static final _timeLinePattern = RegExp(
    r'^\s*(?:₹|rs\.?\s*|inr\s*)?\d{1,2}\s*:\d{2}\b|\d{1,2}\s*:\d{2}\s*(?:am|pm)\b',
    caseSensitive: false,
  );

  static String normalize(String text) {
    var result = text;
    result = result.replaceAll(RegExp(r'[₹₹]'), '₹');
    result = result.replaceAll(RegExp(r'\bR\s*[s5]\.?\b', caseSensitive: false), 'Rs');
    result = result.replaceAll(RegExp(r'\bINR\b', caseSensitive: false), 'Rs');
    result = _joinSplitRupeeAmountLines(result);

    // Per-line rupee OCR cleanup (GPay/PhonePe often misread ₹ as z, 7, F, ?, etc.)
    result = result
        .split(RegExp(r'\r?\n'))
        .map(_normalizeRupeeLine)
        .join('\n');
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

  static String _normalizeRupeeLine(String line) {
    var t = line.trim();
    if (t.isEmpty) return t;

    // Same line: "Rs 90" / "RS90" (never cross-line — avoids RS + timestamp false positives).
    final rsSameLine = RegExp(
      r'^[Rr][s5]\.?\s*(\d{1,6}(?:,\d{3})*(?:\.\d{2})?)\s*$',
    );
    final rsSameLineMatch = rsSameLine.firstMatch(t);
    if (rsSameLineMatch != null) {
      return '₹ ${rsSameLineMatch.group(1)}';
    }
    if (_standaloneRsLine.hasMatch(t)) return t;

    // 7,300 / 7,30,000 — 7 is thousands digit, not misread ₹.
    if (RegExp(r'^7,\d{3}').hasMatch(t)) return t;

    // Letter/symbol misread for ₹ glued to amount: F90 → ₹90, T4 → ₹4.
    final digits = _digitsAfterMisreadRupeePrefix(t);
    if (digits != null) return '₹ $digits';

    // GPay/PhonePe: 7 misread for ₹ only on short lines (72 → ₹2), not 7300/73000.
    final compact = t.replaceAll(',', '');
    if (compact.length <= 3 && compact.startsWith('7')) {
      final sevenShort = RegExp(r'^7(\d{1,2}(?:\.\d{1,2})?)$');
      final shortMatch = sevenShort.firstMatch(compact);
      if (shortMatch != null) {
        final value = double.tryParse(shortMatch.group(1)!);
        if (value != null && value <= 999) {
          return '₹ ${shortMatch.group(1)}';
        }
      }
    }
    final sevenPrefix = RegExp(r'^7[\s.](\d{1,3}(?:\.\d{1,2})?)$');
    final sevenMatch = sevenPrefix.firstMatch(t);
    if (sevenMatch != null) {
      final value = double.tryParse(sevenMatch.group(1)!.replaceAll(',', ''));
      if (value != null && value <= 9999) {
        return '₹ ${sevenMatch.group(1)}';
      }
    }

    return t;
  }

  /// When OCR reads ₹ as a leading letter/symbol, strip it and return the digit part.
  static String? _digitsAfterMisreadRupeePrefix(String line) {
    final t = line.trim();
    if (t.isEmpty || looksLikeTimeLine(t) || _standaloneRsLine.hasMatch(t)) {
      return null;
    }
    if (isBareReferenceNumber(t)) return null;
    // PhonePe transaction IDs: T + long digit run.
    if (RegExp(r'^T\d{8,}$', caseSensitive: false).hasMatch(t)) return null;

    final letterMatch = _letterThenAmount.firstMatch(t);
    if (letterMatch != null) {
      final digits = letterMatch.group(1)!;
      final compact = digits.replaceAll(',', '');
      if (compact.length > 6) return null;
      return digits;
    }

    final symbolMatch = _symbolThenAmount.firstMatch(t);
    if (symbolMatch != null) {
      final digits = symbolMatch.group(1)!;
      if (digits.replaceAll(',', '').length > 6) return null;
      return digits;
    }

    return null;
  }

  /// OCR sometimes splits "₹90" into "RS" on one line and "90" on the next.
  static String _joinSplitRupeeAmountLines(String text) {
    return text.replaceAllMapped(
      RegExp(
        r'(?:^|\n)\s*[Rr][s5]\.?\s*\n\s*(\d{1,6}(?:\.\d{1,2})?)\s*(?=\n|$)',
        multiLine: true,
      ),
      (m) => '${m.start == 0 ? '' : '\n'}₹ ${m.group(1)}',
    );
  }

  static bool looksLikeTimeLine(String line) =>
      _timeLinePattern.hasMatch(line.trim());

  /// Amount from lines like F90 / T4 / z250 where ₹ was misread as a letter.
  static double? ocrMisreadAmountFromLine(String line) {
    final trimmed = line.trim();
    if (looksLikeTimeLine(trimmed)) return null;
    final digits = _digitsAfterMisreadRupeePrefix(trimmed);
    if (digits != null) return parseAmount(digits);
    return null;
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
    r'powered\s+by|message|from:\s|google\s+pay|state\s+bank|'
    r'^t\d{10,}|phonepe\s+transaction|google\s+transaction',
    caseSensitive: false,
  );

  static bool isRejectLine(String line) => rejectLinePattern.hasMatch(line);

  static bool isBareReferenceNumber(String line) {
    final compact = line.replaceAll(RegExp(r'[\s,.-]'), '');
    if (RegExp(r'^T\d{8,}$', caseSensitive: false).hasMatch(compact)) return true;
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

  static double? amountFromLine(String line, {bool allowLargeSolo = false}) {
    final trimmed = line.trim();
    if (isBareReferenceNumber(trimmed)) return null;
    if (looksLikeTimeLine(trimmed)) return null;
    if (_standaloneRsLine.hasMatch(trimmed)) return null;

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
      if (value != null &&
          value >= 25000 &&
          !allowLargeSolo &&
          !amountWithCurrency.hasMatch(trimmed)) {
        return null;
      }
      return value;
    }
    return ocrMisreadAmountFromLine(trimmed);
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

  static int? _indexOfBlockEnd(List<OcrLine> lines, RegExp pattern) {
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i].text)) return i;
    }
    return null;
  }

  static List<OcrLine> _sliceBefore(List<OcrLine> lines, int? endIndex) {
    if (endIndex == null || endIndex <= 0) return lines;
    return lines.sublist(0, endIndex);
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

      final amount = amountFromLine(line.text) ?? ocrMisreadAmountFromLine(line.text);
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

  /// PhonePe header block ends before transfer details / debited-from / credited-to section.
  static double? pickPhonePeHeaderAmount(List<OcrLine> lines) {
    final receivedFromIndex = lines.indexWhere(
      (l) => RegExp(r'^received\s+from\b', caseSensitive: false).hasMatch(l.text.trim()),
    );
    final paidToIndex = lines.indexWhere(
      (l) => RegExp(r'^paid\s+to\b', caseSensitive: false).hasMatch(l.text.trim()),
    );
    final anchorIndex = receivedFromIndex >= 0 &&
            (paidToIndex < 0 || receivedFromIndex <= paidToIndex)
        ? receivedFromIndex
        : paidToIndex;

    final strictEnd = _indexOfBlockEnd(
      lines,
      RegExp(
        r'transfer\s+details|debited\s+from|credited\s+to|phonepe\s+transaction\s+id',
        caseSensitive: false,
      ),
    );
    final strictHeader = _sliceBefore(lines, strictEnd);

    if (anchorIndex >= 0) {
      final windowEnd = (anchorIndex + 8).clamp(0, strictHeader.length);
      final window = strictHeader.sublist(0, windowEnd);
      final inWindow = pickLargestFontAmount(window);
      if (inWindow != null) return inWindow;
    }

    final fromStrict = pickLargestFontAmount(strictHeader);
    if (fromStrict != null) return fromStrict;

    final wideEnd = _indexOfBlockEnd(
      lines,
      RegExp(
        r'debited\s+from|credited\s+to|phonepe\s+transaction\s+id',
        caseSensitive: false,
      ),
    );
    final wideHeader = _sliceBefore(lines, wideEnd);
    if (anchorIndex >= 0) {
      final spatial = _pickAmountNearPaidToSpatial(lines, anchorIndex);
      if (spatial != null) return spatial;
    }

    final fromWide = pickLargestFontAmount(wideHeader);
    if (fromWide != null) return fromWide;

    // Credit receipts: OCR often places the amount only in the "Credited to" footer.
    if (receivedFromIndex >= 0) {
      return _pickPhonePeCreditedToAmount(lines);
    }
    return null;
  }

  /// Amount on the line after "Credited to" / near account mask (PhonePe credit footer).
  static double? _pickPhonePeCreditedToAmount(List<OcrLine> lines) {
    final creditedIndex = lines.indexWhere(
      (l) => RegExp(r'^credited\s+to\b', caseSensitive: false).hasMatch(l.text.trim()),
    );
    if (creditedIndex < 0) return null;

    final creditedTop = lines[creditedIndex].top;
    final footerLines = lines
        .where(
          (l) => l.top > creditedTop && l.top <= creditedTop + 150,
        )
        .toList()
      ..sort((a, b) => a.top.compareTo(b.top));

    for (final line in footerLines) {
      final trimmed = line.text.trim();
      if (RegExp(r'^x{3,}', caseSensitive: false).hasMatch(trimmed)) continue;
      if (isBareReferenceNumber(trimmed)) continue;
      if (RegExp(r'utr\b|phonepe\s+transaction|powered\s+by|axis\s+bank|upi',
              caseSensitive: false)
          .hasMatch(trimmed)) {
        continue;
      }
      final amount = amountFromLine(trimmed) ?? ocrMisreadAmountFromLine(trimmed);
      if (amount != null && amount <= 99999) return amount;
    }
    return pickLargestFontAmount(footerLines);
  }

  /// Amount line often sits left of "Paid to" at the same Y as the merchant name (OCR order ≠ layout).
  static double? _pickAmountNearPaidToSpatial(List<OcrLine> lines, int paidToIndex) {
    if (paidToIndex < 0 || paidToIndex + 1 >= lines.length) return null;

    final anchor = lines[paidToIndex];
    final merchantTop = lines[paidToIndex + 1].top;
    final sectionTop = lines
        .where(
          (l) => RegExp(r'debited\s+from\b|credited\s+to\b', caseSensitive: false)
              .hasMatch(l.text),
        )
        .map((l) => l.top)
        .fold<double?>(null, (min, t) => min == null || t < min ? t : min);
    // Include footer amount lines slightly below "Credited to" (OCR Y can be +60–80px).
    final maxTop = (sectionTop ?? (merchantTop + 200)) + 120;

    double? bestAmount;
    var bestScore = -1.0;

    for (final line in lines) {
      if (line.top < anchor.top - 120 || line.top > maxTop) continue;
      if (RegExp(
        r'debited\s+from|phonepe\s+transaction\s+id|utr\b|transfer\s+details',
        caseSensitive: false,
      ).hasMatch(line.text)) {
        continue;
      }

      final amount = amountFromLine(line.text) ?? ocrMisreadAmountFromLine(line.text);
      if (amount == null) continue;

      var score = 0.0;
      if (line.height >= 28) score += 25;
      if (line.top >= anchor.top - 40 && line.top <= merchantTop + 40) score += 20;
      if (ocrMisreadAmountFromLine(line.text) != null) score += 15;

      if (score > bestScore) {
        bestScore = score;
        bestAmount = amount;
      }
    }
    return bestAmount;
  }

  /// GPay amount sits under "From …" (credit header) or "You paid" / top amount (debit).
  static double? pickGooglePayAmount(List<OcrLine> lines) {
    final hasCreditHeaderFrom = lines.any((l) {
      final t = l.text.trim();
      return RegExp(r'^from\s+[A-Za-z]', caseSensitive: false).hasMatch(t) &&
          !t.contains('(') &&
          !t.contains('@') &&
          !RegExp(r'\bbank\b', caseSensitive: false).hasMatch(t);
    });

    if (hasCreditHeaderFrom) {
      return amountNearLabel(
            lines,
            RegExp(r'^from\b', caseSensitive: false),
            searchLines: 3,
          ) ??
          pickLargestFontAmount(
            lines.sublist(0, (lines.length * 0.55).ceil().clamp(1, lines.length)),
          );
    }

    return amountNearLabel(
          lines,
          RegExp(r'you\s+paid', caseSensitive: false),
          searchLines: 3,
        ) ??
        pickLargestFontAmount(
          lines.sublist(0, (lines.length * 0.55).ceil().clamp(1, lines.length)),
        );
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
