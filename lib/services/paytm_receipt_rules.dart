import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';

/// Strict Paytm receipt rules derived from real OCR samples.
///
/// ## RECEIVED sample (credit)
/// ```
/// Money Received           ← type anchor
/// 2                        ← amount (bare)
/// Rupees Two Only
/// From: Mr POONDLA MURALI  ← merchant (sender)
/// To: Punugoti Ashokachari ← recipient (you), NOT merchant
/// UPI Ref No: 617206003995
/// ```
///
/// ## SPENT sample (debit)
/// ```
/// Paid Successfully        ← type anchor
/// To: Flipkart             ← merchant
/// 147                      ← amount (bare)
/// Rupees One Hundred … Only
/// From: Punugoti …         ← payer detail (you), zone boundary
/// UPI Ref No: 612206896930
/// ```
class PaytmReceiptRules {
  PaytmReceiptRules._();

  static final _moneyReceived = RegExp(r'^money\s+received\b', caseSensitive: false);
  static final _paidSuccessfully = RegExp(r'^paid\s+successfully\b', caseSensitive: false);
  static final _skipAmountLine = RegExp(
    r'rupees\s+.+\s+only|upi\s+ref|upi\s+id|upi_pay|powered|paytm\b|state\s+bank|'
    r'hdfc\s+bank|yes\s+bank|axis\s+bank|@|^\+?\d{10,}$|money\s+received|'
    r'paid\s+successfully|^to:\s|^from:\s',
    caseSensitive: false,
  );
  static final _sevenPrefixMisreadShape = RegExp(r'^7\d,\d{3}$');
  static final _sevenThousandsGrouping = RegExp(r'^7,\d{3}');

  /// P1–P3: Type from anchor lines only.
  static TransactionType? strictType(List<OcrLine> lines) {
    final receivedIdx = _lineIndex(lines, _moneyReceived);
    final paidIdx = _lineIndex(lines, _paidSuccessfully);

    if (receivedIdx >= 0 && paidIdx < 0) return TransactionType.credit;
    if (paidIdx >= 0 && receivedIdx < 0) return TransactionType.debit;
    if (receivedIdx >= 0 && paidIdx >= 0) {
      return receivedIdx < paidIdx ? TransactionType.credit : TransactionType.debit;
    }
    return null;
  }

  /// P4–P7: Merchant / counterparty.
  static String? strictMerchant(List<OcrLine> lines, TransactionType type) {
    if (type == TransactionType.credit) {
      return _creditSender(lines);
    }
    return _debitPayee(lines);
  }

  /// P8–P15: Amount from header zone with multi-hypothesis scoring.
  static double? strictAmount(List<OcrLine> lines, TransactionType type) {
    final anchor = type == TransactionType.credit ? _moneyReceived : _paidSuccessfully;
    final anchorIdx = _lineIndex(lines, anchor);
    if (anchorIdx < 0) return null;

    final headerEnd = _headerEndIndex(lines);
    final start = anchorIdx + 1;
    if (start >= headerEnd) return null;

    return _bestAmountFromLines(lines.sublist(start, headerEnd));
  }

  static DateTime? strictTimestamp(String fullText) =>
      ReceiptUidExtractor.extractTransactionDateTime(fullText);

  /// P16: UPI Ref No.
  static String? strictUid(String fullText, List<OcrLine> lines) {
    final inline = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'upi\s+ref\s+no[:\s#-]*([0-9]{8,})', caseSensitive: false),
    );
    if (inline != null) return inline;

    final labelIdx = _lineIndex(
      lines,
      RegExp(r'^upi\s+ref', caseSensitive: false),
    );
    if (labelIdx >= 0) {
      final sameLine = RegExp(
        r'upi\s+ref\s+no[:\s#-]*([0-9]{8,})',
        caseSensitive: false,
      ).firstMatch(lines[labelIdx].text);
      if (sameLine != null) return sameLine.group(1);

      if (labelIdx + 1 < lines.length) {
        final next = lines[labelIdx + 1].text.trim().replaceAll(RegExp(r'[\s,.]'), '');
        if (RegExp(r'^\d{8,}$').hasMatch(next)) return next;
      }
    }

    return null;
  }

  static bool lineLooksLikeAmount(String line) => _lineIsAmountCandidate(line);

  static int _headerEndIndex(List<OcrLine> lines) {
    final candidates = [
      _lineIndex(lines, RegExp(r'^from:\s', caseSensitive: false)),
      _lineIndex(lines, RegExp(r'^upi\s+id\b', caseSensitive: false)),
      _lineIndex(lines, RegExp(r'^upi\s+ref', caseSensitive: false)),
      _lineIndex(lines, RegExp(r'^state\s+bank', caseSensitive: false)),
    ].where((i) => i >= 0);
    if (candidates.isEmpty) return lines.length;
    return candidates.reduce((a, b) => a < b ? a : b);
  }

  static String? _creditSender(List<OcrLine> lines) {
    final anchorIdx = _lineIndex(lines, _moneyReceived);
    final start = anchorIdx >= 0 ? anchorIdx + 1 : 0;
    for (var i = start; i < lines.length; i++) {
      final trimmed = lines[i].text.trim();
      final fromMatch = RegExp(r'^from:\s*(.+)$', caseSensitive: false).firstMatch(trimmed);
      if (fromMatch == null) continue;
      final name = fromMatch.group(1)!.trim();
      if (_isValidMerchantName(name)) return name;
    }
    return null;
  }

  static String? _debitPayee(List<OcrLine> lines) {
    final anchorIdx = _lineIndex(lines, _paidSuccessfully);
    final start = anchorIdx >= 0 ? anchorIdx + 1 : 0;
    for (var i = start; i < lines.length; i++) {
      final trimmed = lines[i].text.trim();
      final toMatch = RegExp(r'^to:\s*(.+)$', caseSensitive: false).firstMatch(trimmed);
      if (toMatch == null) continue;
      final name = toMatch.group(1)!.trim();
      if (_isValidMerchantName(name)) return name;
    }
    return null;
  }

  static bool _isValidMerchantName(String name) {
    if (name.length < 2 || name.length > 80) return false;
    if (name.contains('@')) return false;
    if (RegExp(r'^paytm\b', caseSensitive: false).hasMatch(name)) return false;
    if (_skipAmountLine.hasMatch(name)) return false;
    return true;
  }

  static int _lineIndex(List<OcrLine> lines, RegExp pattern) {
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i].text.trim())) return i;
    }
    return -1;
  }

  static bool _lineIsAmountCandidate(String line) {
    final trimmed = line.trim();
    if (ReceiptTextUtils.amountFromLine(trimmed, allowLargeSolo: true) != null) {
      return true;
    }
    if (ReceiptTextUtils.ocrMisreadAmountFromLine(trimmed) != null) return true;
    final compact = trimmed.replaceAll(RegExp(r'[\s]'), '');
    if (_sevenPrefixMisreadShape.hasMatch(compact)) return true;
    if (_sevenThousandsGrouping.hasMatch(compact)) return true;
    return RegExp(r'^[\d,]+(?:\.\d{1,2})?$').hasMatch(trimmed);
  }

  static double? _bestAmountFromLines(List<OcrLine> lines) {
    if (lines.isEmpty) return null;

    final maxHeight = lines.map((l) => l.height).reduce((a, b) => a > b ? a : b);
    final amountScores = <double, double>{};
    final amountLineHits = <double, int>{};

    for (final line in lines) {
      final trimmed = line.text.trim();
      if (trimmed.isEmpty || _skipAmountLine.hasMatch(trimmed)) continue;
      if (ReceiptTextUtils.isBareReferenceNumber(trimmed)) continue;
      if (ReceiptTextUtils.looksLikeTimeLine(trimmed)) continue;

      final hypotheses = _hypothesesFromLine(trimmed);
      if (hypotheses.isEmpty) continue;

      final heightScore = maxHeight > 0 ? (line.height / maxHeight) * 40 : 0.0;
      for (final h in hypotheses) {
        amountScores[h.amount] = (amountScores[h.amount] ?? 0) + h.score + heightScore;
        amountLineHits[h.amount] = (amountLineHits[h.amount] ?? 0) + 1;
      }
    }

    if (amountScores.isEmpty) return null;

    for (final entry in amountLineHits.entries) {
      if (entry.value >= 2) {
        amountScores[entry.key] = (amountScores[entry.key] ?? 0) + 35 * (entry.value - 1);
      }
    }

    double? best;
    var bestScore = -1.0;
    for (final entry in amountScores.entries) {
      if (entry.value > bestScore) {
        bestScore = entry.value;
        best = entry.key;
      }
    }
    return best;
  }

  static List<_AmountHypothesis> _hypothesesFromLine(String line) {
    final trimmed = line.trim();
    final compact = trimmed.replaceAll(RegExp(r'[\s]'), '');
    final hasCurrency = ReceiptTextUtils.amountWithCurrency.hasMatch(trimmed) ||
        ReceiptTextUtils.amountBeforeCurrency.hasMatch(trimmed);

    final globalRaw = ReceiptTextUtils.amountFromLine(trimmed);
    final zoneRaw = ReceiptTextUtils.amountFromLine(trimmed, allowLargeSolo: true);
    final letterMisread = ReceiptTextUtils.ocrMisreadAmountFromLine(trimmed);
    final stripSeven = _tryStripSevenMisread(trimmed, globalRaw);

    final byAmount = <double, _AmountHypothesis>{};

    void add(double? amount, double score) {
      if (amount == null || amount <= 0) return;
      final existing = byAmount[amount];
      if (existing == null || score > existing.score) {
        byAmount[amount] = _AmountHypothesis(amount, score);
      }
    }

    if (zoneRaw != null) {
      var score = 10.0;
      if (hasCurrency) score += 30;
      if (zoneRaw < 25000) {
        score += 15;
      } else if (!_looksLikeSevenPrefixMisread(compact)) {
        score += 10;
      }
      if (globalRaw == null && zoneRaw >= 25000 && !_looksLikeSevenPrefixMisread(compact)) {
        score -= 10;
      }
      add(zoneRaw, score);
    }

    if (letterMisread != null && letterMisread != zoneRaw) {
      add(letterMisread, 22);
    }

    if (stripSeven != null) {
      var score = 8.0;
      if (globalRaw == null) score += 28;
      if (_looksLikeSevenPrefixMisread(compact)) score += 22;
      if (zoneRaw != null && stripSeven < zoneRaw / 5) score -= 8;
      add(stripSeven, score);
    }

    final solo = RegExp(r'^([\d,]+(?:\.\d{1,2})?)$').firstMatch(trimmed);
    if (solo != null && zoneRaw == null && letterMisread == null) {
      add(ReceiptTextUtils.parseAmount(solo.group(1)), 5);
    }

    return byAmount.values.toList();
  }

  static bool _looksLikeSevenPrefixMisread(String compact) =>
      _sevenPrefixMisreadShape.hasMatch(compact) ||
      RegExp(r'^7\d{4,}$').hasMatch(compact.replaceAll(',', ''));

  static double? _tryStripSevenMisread(String trimmed, double? globalRaw) {
    final compact = trimmed.replaceAll(RegExp(r'[\s]'), '');
    if (_sevenThousandsGrouping.hasMatch(compact)) return null;

    final digits = compact.replaceAll(',', '');
    if (digits.length < 2 || !digits.startsWith('7')) return null;
    if (globalRaw != null && globalRaw < 25000) return null;

    final stripped = ReceiptTextUtils.parseAmount(digits.substring(1));
    if (stripped == null || stripped <= 0) return null;

    if (_looksLikeSevenPrefixMisread(compact) || globalRaw == null) {
      return stripped;
    }

    return null;
  }
}

class _AmountHypothesis {
  const _AmountHypothesis(this.amount, this.score);

  final double amount;
  final double score;
}
