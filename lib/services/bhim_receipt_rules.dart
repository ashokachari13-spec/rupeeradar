import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_amount_resolver.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';

/// Strict BHIM receipt rules (B0–B23) derived from real OCR samples.
///
/// ## RECEIVED sample (credit)
/// ```
/// Banking Name
/// NPCI BHIM
/// Transaction ID
/// 103081049006
/// From UPI ID
/// Credited account        ← type anchor
/// 6.00                    ← amount (bare; skip tick/OCR noise lines)
/// Received                ← credit confirm
/// ```
///
/// ## SPENT sample (debit)
/// ```
/// Banking Name
/// Google Play
/// Transaction ID
/// Paid to Google          ← type anchor
/// 7159.00                 ← amount (bare)
/// 120010941796
/// ```
class BhimReceiptRules {
  BhimReceiptRules._();

  static final _creditedAccount = RegExp(r'^credited\s+acc(?:ount)?\b', caseSensitive: false);
  static final _paidTo = RegExp(r'^paid\s+to\b', caseSensitive: false);
  static final _received = RegExp(r'^received\b$', caseSensitive: false);
  static final _debitedFrom = RegExp(r'^debited\s+from\b', caseSensitive: false);
  static final _fromUpiId = RegExp(r'^from\s+up[l]?i\s+id\b', caseSensitive: false);
  static final _bankingName = RegExp(r'^banking\s+name\b', caseSensitive: false);
  static final _skipAmountLine = RegExp(
    r'process\s+details|transaction\s+id|banking\s+name|date\s*&?\s*time|share|'
    r'screenshot|paid\s+to|credited\s+account|^received\b|debited\s+from|powered\s+by|'
    r'^bhim\b|unified\s+payment|@|^\+?\d{10,}$|state\s+bank|remarks|from\s+upi|'
    r'split\s+this|more\s+details|hide\s+details|bharat\s+interface|payment\s+received\s+by|'
    r'payment\s+initiated|bhimcashback|npci',
    caseSensitive: false,
  );
  static final _sevenPrefixMisreadShape = RegExp(r'^7\d,\d{3}$');
  static final _sevenThousandsGrouping = RegExp(r'^7,\d{3}');
  static final _glyphNoiseLine = RegExp(
    r'^[0OoO\.✓√✔vV\|\-–—_]+$', 
  );
  static final _tickNoiseLine = RegExp(
    r'^[\u2713\u2714\u221A\u2713\uFFFD]{1,3}$',
  );

  /// B1–B5: Type from BHIM-specific anchor lines.
  static TransactionType? strictType(List<OcrLine> lines, String fullText) {
    final creditedIdx = _lineIndex(lines, _creditedAccount);
    final paidToIdx = _lineIndex(lines, _paidTo);
    final receivedIdx = _lineIndex(lines, _received);
    final debitedIdx = _lineIndex(lines, _debitedFrom);
    final fromUpiIdx = _lineIndex(lines, _fromUpiId);

    if (creditedIdx >= 0 && paidToIdx >= 0) {
      return creditedIdx < paidToIdx ? TransactionType.credit : TransactionType.debit;
    }
    if (creditedIdx >= 0) return TransactionType.credit;
    if (receivedIdx >= 0 && paidToIdx < 0) return TransactionType.credit;
    if (fromUpiIdx >= 0 && paidToIdx < 0 && (receivedIdx >= 0 || creditedIdx >= 0)) {
      return TransactionType.credit;
    }
    if (debitedIdx >= 0) return TransactionType.debit;
    if (paidToIdx >= 0) return TransactionType.debit;

    final lower = fullText.toLowerCase();
    final hasCredited = RegExp(r'\bcredited\s+acc(?:ount)?\b').hasMatch(lower);
    final hasPaidTo = RegExp(r'\bpaid\s+to\b').hasMatch(lower);
    if (hasCredited && !hasPaidTo) return TransactionType.credit;
    if (hasPaidTo && !hasCredited) return TransactionType.debit;
    if (RegExp(r'\bdebited\s+from\b').hasMatch(lower)) return TransactionType.debit;

    return null;
  }

  /// B6–B9: Merchant from Banking Name label or Paid to line.
  static String? strictMerchant(List<OcrLine> lines, TransactionType type) {
    final bankingMerchant = _lineAfterLabel(lines, _bankingName);
    if (bankingMerchant != null && _isValidMerchantName(bankingMerchant)) {
      return bankingMerchant;
    }

    if (type == TransactionType.debit) {
      final paidToIdx = _lineIndex(lines, _paidTo);
      if (paidToIdx >= 0) {
        final match = RegExp(
          r'^paid\s+to\s+(.+)$',
          caseSensitive: false,
        ).firstMatch(lines[paidToIdx].text.trim());
        if (match != null) {
          final name = match.group(1)!.trim();
          if (_isValidMerchantName(name)) return name;
        }
      }
    }

    return null;
  }

  /// B12–B20: Amount from type-specific zone with multi-hypothesis scoring.
  static AmountResolution strictAmount(List<OcrLine> lines, TransactionType type) {
    if (type == TransactionType.credit) {
      final anchorIdx = _lineIndex(lines, _creditedAccount);
      if (anchorIdx >= 0) {
        final start = anchorIdx + 1;
        final end = _creditAmountEndIndex(lines, start);
        if (start < end) {
          final fromCredited = _resolve(lines.sublist(start, end));
          if (fromCredited.amount != null) return fromCredited;
        }
      }

      // Fallback: bare amount between Received and Process details / State Bank.
      final receivedIdx = _lineIndex(lines, _received);
      if (receivedIdx >= 0) {
        final start = receivedIdx + 1;
        final end = _creditAmountEndIndex(lines, start);
        if (start < end) {
          return _resolve(lines.sublist(start, end));
        }
      }
      return AmountResolution.none;
    }

    final anchorIdx = _lineIndex(lines, _paidTo);
    if (anchorIdx < 0) return AmountResolution.none;
    final start = anchorIdx + 1;
    final end = _debitAmountEndIndex(lines, start);
    if (start >= end) return AmountResolution.none;
    return _resolve(lines.sublist(start, end));
  }

  static DateTime? strictTimestamp(String fullText) =>
      ReceiptUidExtractor.extractTransactionDateTime(fullText);

  /// B21: Transaction ID — may appear several lines after the label on BHIM receipts.
  static String? strictUid(String fullText, List<OcrLine> lines) {
    final inline = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'transaction\s+id[:\s#-]*([0-9]{8,})', caseSensitive: false),
    );
    if (inline != null) return inline;

    final labelIdx = _lineIndex(
      lines,
      RegExp(r'^transaction\s+id\b', caseSensitive: false),
    );
    if (labelIdx < 0) return null;

    final sameLine = RegExp(
      r'transaction\s+id[:\s#-]*([0-9]{8,})',
      caseSensitive: false,
    ).firstMatch(lines[labelIdx].text);
    if (sameLine != null) return sameLine.group(1);

    for (var i = labelIdx + 1; i < lines.length && i <= labelIdx + 10; i++) {
      final trimmed = lines[i].text.trim();
      if (trimmed.isEmpty) continue;
      if (_paidTo.hasMatch(trimmed) || _creditedAccount.hasMatch(trimmed)) continue;
      if (RegExp(r'^banking\s+name\b|^date\s*&?\s*time\b', caseSensitive: false).hasMatch(trimmed)) {
        break;
      }

      final compact = trimmed.replaceAll(RegExp(r'[\s,.]'), '');
      final digits = RegExp(r'^(\d{10,})').firstMatch(compact);
      if (digits != null) return digits.group(1);
    }

    return null;
  }

  static bool lineLooksLikeAmount(String line) => _hypothesesFromLine(line).isNotEmpty;

  static int _creditAmountEndIndex(List<OcrLine> lines, int start) {
    final patterns = [
      RegExp(r'^process\s+details\b', caseSensitive: false),
      _received,
      RegExp(r'^state\s+bank', caseSensitive: false),
      RegExp(r'^date\s*&?\s*time\b', caseSensitive: false),
      RegExp(r'^remarks\b', caseSensitive: false),
      RegExp(r'^debited\s+from\b', caseSensitive: false),
      _fromUpiId,
    ];
    return _firstIndexAfter(lines, start, patterns);
  }

  static int _debitAmountEndIndex(List<OcrLine> lines, int start) {
    final patterns = [
      RegExp(r'^share\b', caseSensitive: false),
      RegExp(r'^date\s*&?\s*time\b', caseSensitive: false),
      RegExp(r'^more\s+details\b', caseSensitive: false),
      RegExp(r'^remarks\b', caseSensitive: false),
      _bankingName,
    ];
    return _firstIndexAfter(lines, start, patterns);
  }

  static int _firstIndexAfter(List<OcrLine> lines, int start, List<RegExp> patterns) {
    for (var i = start; i < lines.length; i++) {
      final trimmed = lines[i].text.trim();
      for (final pattern in patterns) {
        if (pattern.hasMatch(trimmed)) return i;
      }
    }
    return lines.length;
  }

  static String? _lineAfterLabel(List<OcrLine> lines, RegExp label) {
    final idx = _lineIndex(lines, label);
    if (idx < 0 || idx + 1 >= lines.length) return null;
    return lines[idx + 1].text.trim();
  }

  static bool _isValidMerchantName(String name) {
    if (name.length < 2 || name.length > 80) return false;
    if (name.contains('@')) return false;
    if (RegExp(r'^bhim\s*-', caseSensitive: false).hasMatch(name)) return false;
    if (RegExp(r"^bharat'?s own", caseSensitive: false).hasMatch(name)) return false;
    if (ReceiptTextUtils.isBareReferenceNumber(name)) return false;
    if (RegExp(r'^payment\s+received\s+by\b', caseSensitive: false).hasMatch(name)) {
      return false;
    }
    return true;
  }

  static bool _isGlyphNoiseLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.length > 4) return false;
    if (_glyphNoiseLine.hasMatch(trimmed)) return true;
    if (_tickNoiseLine.hasMatch(trimmed)) return true;
    if (RegExp(r'^0+\.?0*$').hasMatch(trimmed)) return true;
    return false;
  }

  static int _lineIndex(List<OcrLine> lines, RegExp pattern) {
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i].text.trim())) return i;
    }
    return -1;
  }

  static AmountResolution _resolve(List<OcrLine> lines) {
    final zone = lines.where((l) {
      final t = l.text.trim();
      if (t.isEmpty || _skipAmountLine.hasMatch(t)) return false;
      if (_isGlyphNoiseLine(t)) return false;
      return true;
    }).toList();
    final resolved = ReceiptAmountResolver.resolve(zone);
    if (resolved.amount != null) return resolved;
    // Legacy scorer handles BHIM-only OCR quirks (tick/zero noise) not yet
    // covered by the shared resolver.
    final legacy = _bestAmountFromLines(lines);
    return legacy == null || legacy <= 0
        ? AmountResolution.none
        : AmountResolution(amount: legacy, note: 'Amount read without ₹ symbol — please confirm');
  }

  static double? _bestAmountFromLines(List<OcrLine> lines) {
    if (lines.isEmpty) return null;

    final maxHeight = lines.map((l) => l.height).reduce((a, b) => a > b ? a : b);
    final amountScores = <double, double>{};
    final amountLineHits = <double, int>{};

    for (final line in lines) {
      final trimmed = line.text.trim();
      if (trimmed.isEmpty || _skipAmountLine.hasMatch(trimmed)) continue;
      if (_isGlyphNoiseLine(trimmed)) continue;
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

    // B17: deprioritize spurious zero from green-tick OCR when other amounts exist.
    if (amountScores.length > 1 && amountScores.containsKey(0)) {
      amountScores.remove(0);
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
    if (_isGlyphNoiseLine(trimmed)) return const [];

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
      if (RegExp(r'\.\d{1,2}$').hasMatch(trimmed.replaceAll(',', ''))) score += 12;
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

    // B19: 7159.00 is a real amount — do not strip when decimal grouping present.
    if (RegExp(r'^7\d{3,}\.\d{2}$').hasMatch(digits)) return null;

    if (globalRaw != null && globalRaw < 25000) return null;

    final stripped = ReceiptTextUtils.parseAmount(digits.substring(1));
    if (stripped == null || stripped <= 0) return null;

    if (_looksLikeSevenPrefixMisread(compact) || globalRaw == null) {
      return stripped;
    }

    if (digits.length <= 4) {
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
