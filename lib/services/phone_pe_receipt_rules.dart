import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';

/// Strict PhonePe receipt rules derived from real OCR samples.
///
/// ## RECEIVED sample (credit)
/// ```
/// Transaction Successful
/// 03:47 pm on 21 Jun 2026
/// Received from          ← type anchor
/// Murali Thammudu        ← merchant
/// +917842403035
/// Banking Name : Pundala Murali
/// … Transfer Details …
/// Credited to            ← credit confirm
/// XXXXXX4938
/// UTR: …
/// T4                     ← amount footer (₹ misread as letter)
/// ```
///
/// ## SPENT sample (debit)
/// ```
/// Transaction Successful
/// R                      ← lone ₹ misread in header
/// 03:13 pm on 26 Jun 2026
/// Paid to                ← type anchor
/// RAVISHETTY             ← merchant
/// …@ibl
/// … Debited from …       ← debit confirm
/// 785 / 785              ← amount footer (7 = ₹ misread as digit)
/// ```
class PhonePeReceiptRules {
  PhonePeReceiptRules._();

  static final _transferDetails = RegExp(r'transfer\s+details', caseSensitive: false);
  static final _receivedFrom = RegExp(r'^received\s+from$', caseSensitive: false);
  static final _paidTo = RegExp(r'^paid\s+to$', caseSensitive: false);
  static final _creditedTo = RegExp(r'^credited\s+to$', caseSensitive: false);
  static final _debitedFrom = RegExp(r'^debited\s+from$', caseSensitive: false);
  static final _loneRupeeMarker = RegExp(r'^[Rr]$|^[Rr][s5]\.?$');
  static final _skipAmountLine = RegExp(
    r'utr\b|phonepe\s+transaction|powered\s+by|axis\s+bank|yes\s+bank|upi\b|'
    r'^x{3,}|^\+?\d{10,}$|@',
    caseSensitive: false,
  );

  /// ₹ misread as 7 glued to comma-group: 73,000 → ₹3,000 (not 7,300 thousands digit).
  static final _sevenPrefixMisreadShape = RegExp(r'^7\d,\d{3}$');

  /// 7 is the thousands digit (7,300 / 7,30,000) — do not strip leading 7.
  static final _sevenThousandsGrouping = RegExp(r'^7,\d{3}');

  /// R1–R5: Type from anchor lines only — no scoring.
  static TransactionType? strictType(List<OcrLine> lines) {
    final receivedIdx = _lineIndex(lines, _receivedFrom);
    final paidIdx = _lineIndex(lines, _paidTo);

    if (receivedIdx >= 0 && paidIdx < 0) return TransactionType.credit;
    if (paidIdx >= 0 && receivedIdx < 0) return TransactionType.debit;
    if (receivedIdx >= 0 && paidIdx >= 0) {
      return receivedIdx < paidIdx ? TransactionType.credit : TransactionType.debit;
    }
    return null;
  }

  /// R6–R7: Merchant from the line after the type anchor.
  static String? strictMerchant(List<OcrLine> lines, TransactionType type) {
    final anchor = type == TransactionType.credit ? _receivedFrom : _paidTo;
    final idx = _lineIndex(lines, anchor);
    if (idx < 0) return null;

    for (var i = idx + 1; i < lines.length && i <= idx + 3; i++) {
      final name = lines[i].text.trim();
      if (name.isEmpty || _skipAmountLine.hasMatch(name)) continue;
      if (name.contains('@')) continue;
      if (RegExp(r'^\+?\d{10,}$').hasMatch(name.replaceAll(RegExp(r'[\s-]'), ''))) {
        continue;
      }
      if (ReceiptTextUtils.isRejectLine(name)) continue;
      if (_lineIsAmountCandidate(name)) continue;
      if (_transferDetails.hasMatch(name)) break;
      if (name.length >= 2 && name.length <= 60) return name;
    }
    return null;
  }

  /// R8–R15: Amount from header + footer zones with multi-hypothesis scoring.
  static double? strictAmount(List<OcrLine> lines, TransactionType type) {
    final headerMarker = _hasLoneRupeeMarkerInHeader(lines);
    final anchorIdx = type == TransactionType.credit
        ? _lineIndex(lines, _receivedFrom)
        : _lineIndex(lines, _paidTo);
    final endIdx = _headerEndIndex(lines);
    final footerAnchor = type == TransactionType.credit ? _creditedTo : _debitedFrom;

    final zoneLines = <OcrLine>[];

    if (anchorIdx >= 0 && endIdx > anchorIdx) {
      final start = (anchorIdx + 1).clamp(0, lines.length);
      final end = endIdx.clamp(0, lines.length);
      if (start < end) zoneLines.addAll(lines.sublist(start, end));
    }

    final footerIdx = _lineIndex(lines, footerAnchor);
    if (footerIdx >= 0 && footerIdx + 1 < lines.length) {
      zoneLines.addAll(lines.sublist(footerIdx + 1));
    }

    if (zoneLines.isNotEmpty) {
      final fromZones = _bestAmountFromLines(zoneLines, headerMarker: headerMarker);
      if (fromZones != null) return fromZones;
    }

    return _amountFromBankingNameGlue(lines);
  }

  static int _headerEndIndex(List<OcrLine> lines) {
    final candidates = [
      _lineIndex(lines, _transferDetails),
      _lineIndex(lines, _creditedTo),
      _lineIndex(lines, _debitedFrom),
      _lineIndex(lines, RegExp(r'^phonepe\s+transaction\s+id', caseSensitive: false)),
    ].where((i) => i >= 0);
    if (candidates.isEmpty) return lines.length;
    return candidates.reduce((a, b) => a < b ? a : b);
  }

  static DateTime? strictTimestamp(String fullText) =>
      ReceiptUidExtractor.extractTransactionDateTime(fullText);

  static String? strictUid(String fullText) {
    return ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(r'utr[:\s#-]*([0-9]{8,})', caseSensitive: false),
        ) ??
        ReceiptTextUtils.firstMatch(
          fullText,
          RegExp(
            r'phonepe\s+transaction\s+id[:\s#-]*([A-Za-z0-9]{8,})',
            caseSensitive: false,
          ),
        );
  }

  static int _lineIndex(List<OcrLine> lines, RegExp pattern) {
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i].text.trim())) return i;
    }
    return -1;
  }

  /// R12: standalone R / Rs line between title and Paid/Received anchor.
  static bool _hasLoneRupeeMarkerInHeader(List<OcrLine> lines) {
    final anchorIdx = [
      _lineIndex(lines, _receivedFrom),
      _lineIndex(lines, _paidTo),
    ].where((i) => i >= 0).fold<int?>(null, (min, i) => min == null || i < min ? i : min);

    final end = anchorIdx ?? lines.length;
    for (var i = 0; i < end; i++) {
      if (_loneRupeeMarker.hasMatch(lines[i].text.trim())) return true;
    }
    return false;
  }

  static double? _bestAmountFromLines(
    List<OcrLine> lines, {
    required bool headerMarker,
  }) {
    if (lines.isEmpty) return null;

    final maxHeight = lines.map((l) => l.height).reduce((a, b) => a > b ? a : b);
    final amountScores = <double, double>{};
    final amountLineHits = <double, int>{};

    for (final line in lines) {
      final trimmed = line.text.trim();
      if (trimmed.isEmpty || _skipAmountLine.hasMatch(trimmed)) continue;
      if (ReceiptTextUtils.isBareReferenceNumber(trimmed)) continue;
      if (_loneRupeeMarker.hasMatch(trimmed)) continue;

      final hypotheses = _hypothesesFromLine(trimmed, headerMarker: headerMarker);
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

  static List<_AmountHypothesis> _hypothesesFromLine(
    String line, {
    required bool headerMarker,
  }) {
    final trimmed = line.trim();
    final compact = trimmed.replaceAll(RegExp(r'[\s]'), '');
    final hasCurrency = ReceiptTextUtils.amountWithCurrency.hasMatch(trimmed) ||
        ReceiptTextUtils.amountBeforeCurrency.hasMatch(trimmed);

    final globalRaw = ReceiptTextUtils.amountFromLine(trimmed);
    final zoneRaw = ReceiptTextUtils.amountFromLine(trimmed, allowLargeSolo: true);
    final letterMisread = ReceiptTextUtils.ocrMisreadAmountFromLine(trimmed);
    final stripSeven = _tryStripSevenMisread(trimmed, globalRaw, headerMarker: headerMarker);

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
      if (headerMarker && compact.replaceAll(',', '').length == 3) score += 20;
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

  static double? _tryStripSevenMisread(
    String trimmed,
    double? globalRaw, {
    required bool headerMarker,
  }) {
    final compact = trimmed.replaceAll(RegExp(r'[\s]'), '');
    if (_sevenThousandsGrouping.hasMatch(compact)) return null;

    final digits = compact.replaceAll(',', '');
    if (digits.length < 2 || !digits.startsWith('7')) return null;
    if (globalRaw != null && globalRaw < 25000) return null;

    final stripped = ReceiptTextUtils.parseAmount(digits.substring(1));
    if (stripped == null || stripped <= 0) return null;

    if (digits.length == 3 && headerMarker) return stripped;

    if (_looksLikeSevenPrefixMisread(compact) || globalRaw == null) {
      return stripped;
    }

    return null;
  }

  static bool lineLooksLikeAmount(String line) => _lineIsAmountCandidate(line);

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

  /// R15: Banking Name …Murali1 → ₹1 when amount line missing from OCR.
  static double? _amountFromBankingNameGlue(List<OcrLine> lines) {
    for (final line in lines) {
      final match = RegExp(
        r'^banking\s+name\s*:?\s*.+?(\d{1,4})$',
        caseSensitive: false,
      ).firstMatch(line.text.trim());
      if (match == null) continue;
      final digits = match.group(1)!;
      if (digits.length > 3) continue;
      final value = ReceiptTextUtils.parseAmount(digits);
      if (value != null && value <= 9999) return value;
    }
    return null;
  }
}

class _AmountHypothesis {
  const _AmountHypothesis(this.amount, this.score);

  final double amount;
  final double score;
}
