import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_text_utils.dart';
import 'receipt_uid_extractor.dart';

/// Strict Google Pay receipt rules derived from real OCR samples.
///
/// ## RECEIVED sample (credit)
/// ```
/// From Gs GANESH           ← credit type anchor (header)
/// +91 93607 02739
/// 500                      ← amount
/// 25 Jun 2026, 6:13 pm
/// Completed                ← zone boundary
/// To: PUNUGOTI ASHOKACHARI ← recipient (you), NOT merchant
/// From: RAJAGANESH GS (HDFC Bank)
/// UPI transaction ID
/// CICAgNjdqJHYRW
/// ```
///
/// ## SPENT sample (debit)
/// ```
/// BEYOND HORIZONS TRAVEL…   ← header display name
/// ₹15
/// Completed
/// From: PUNUGOTI … (Bank)  ← payer detail, NOT type anchor
/// To Zomato                ← merchant
/// UPI transaction ID 617587697825
/// ```
class GooglePayReceiptRules {
  GooglePayReceiptRules._();

  static final _completed = RegExp(r'^completed\b', caseSensitive: false);
  static final _youPaid = RegExp(r'^you\s+paid\b', caseSensitive: false);
  static final _skipAmountLine = RegExp(
    r'upi\s+transaction|google\s+transaction|powered\s+by|unified\s+payment|'
    r'g\s*pay|google\s+pay|upiintent|payments\s+may\s+take|state\s+bank|'
    r'^\+?\d{10,}$|@|completed\b',
    caseSensitive: false,
  );
  static final _sevenPrefixMisreadShape = RegExp(r'^7\d,\d{3}$');
  static final _sevenThousandsGrouping = RegExp(r'^7,\d{3}');

  /// G1–G5: Type from header-zone anchors only.
  static TransactionType? strictType(List<OcrLine> lines) {
    if (_lineIndex(lines, _completed) < 0) return null;
    if (_creditHeaderFromIndex(lines) >= 0) return TransactionType.credit;
    return TransactionType.debit;
  }

  /// G6–G10: Merchant / counterparty.
  static String? strictMerchant(List<OcrLine> lines, TransactionType type) {
    if (type == TransactionType.credit) {
      return _creditHeaderSender(lines);
    }

    final completedIdx = _lineIndex(lines, _completed);
    if (completedIdx >= 0) {
      for (var i = completedIdx + 1; i < lines.length; i++) {
        final trimmed = lines[i].text.trim();
        final toMatch = RegExp(r'^to:?\s*(.+)$', caseSensitive: false).firstMatch(trimmed);
        if (toMatch == null) continue;
        final name = toMatch.group(1)!.trim();
        if (_isValidMerchantName(name)) return name;
      }
    }

    return _headerDisplayMerchant(lines);
  }

  /// G11–G18: Amount from header zone with multi-hypothesis scoring.
  static double? strictAmount(List<OcrLine> lines, TransactionType type) {
    final completedIdx = _lineIndex(lines, _completed);
    final headerEnd = completedIdx >= 0 ? completedIdx : lines.length;
    if (headerEnd <= 0) return null;

    final List<OcrLine> zoneLines;
    if (type == TransactionType.credit) {
      final fromIdx = _creditHeaderFromIndex(lines);
      if (fromIdx < 0) return null;
      final start = fromIdx + 1;
      if (start >= headerEnd) return null;
      zoneLines = lines.sublist(start, headerEnd);
    } else {
      zoneLines = lines.sublist(0, headerEnd);
    }

    return _bestAmountFromLines(zoneLines);
  }

  static DateTime? strictTimestamp(String fullText) =>
      ReceiptUidExtractor.extractTransactionDateTime(fullText);

  /// G19: UPI ID first, orphan header numeric, then Google txn ID.
  static String? strictUid(String fullText, List<OcrLine> lines) {
    final inlineUpi = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'upi\s+transaction\s+id[:\s#-]*([0-9]{8,})', caseSensitive: false),
    );
    if (inlineUpi != null) return inlineUpi;

    final upiLabelIdx = _lineIndex(
      lines,
      RegExp(r'^upi\s+transaction\s+id\b', caseSensitive: false),
    );
    if (upiLabelIdx >= 0) {
      final sameLine = RegExp(
        r'upi\s+transaction\s+id[:\s#-]*([0-9]{8,})',
        caseSensitive: false,
      ).firstMatch(lines[upiLabelIdx].text);
      if (sameLine != null) return sameLine.group(1);

      if (upiLabelIdx + 1 < lines.length) {
        final next = lines[upiLabelIdx + 1].text.trim().replaceAll(RegExp(r'[\s,.]'), '');
        if (RegExp(r'^\d{8,}$').hasMatch(next)) return next;
      }
    }

    final completedIdx = _lineIndex(lines, _completed);
    final headerEnd = completedIdx >= 0 ? completedIdx : lines.length;
    for (var i = 0; i < headerEnd; i++) {
      final compact = lines[i].text.trim().replaceAll(RegExp(r'[\s,.]'), '');
      if (RegExp(r'^\d{10,14}$').hasMatch(compact)) return compact;
    }

    final googleInline = ReceiptTextUtils.firstMatch(
      fullText,
      RegExp(r'google\s+transaction\s+id[:\s#-]*([A-Za-z0-9]{6,})', caseSensitive: false),
    );
    if (googleInline != null) return googleInline;

    final googleLabelIdx = _lineIndex(
      lines,
      RegExp(r'^google\s+transaction\s+id\b', caseSensitive: false),
    );
    if (googleLabelIdx >= 0 && googleLabelIdx + 1 < lines.length) {
      final next = lines[googleLabelIdx + 1].text.trim();
      if (RegExp(r'^[A-Za-z0-9]{6,}$').hasMatch(next)) return next;
    }

    return null;
  }

  static int _lineIndex(List<OcrLine> lines, RegExp pattern) {
    for (var i = 0; i < lines.length; i++) {
      if (pattern.hasMatch(lines[i].text.trim())) return i;
    }
    return -1;
  }

  static int _creditHeaderFromIndex(List<OcrLine> lines) {
    final completedIdx = _lineIndex(lines, _completed);
    final end = completedIdx >= 0 ? completedIdx : lines.length;
    for (var i = 0; i < end; i++) {
      if (_isCreditHeaderFromLine(lines[i].text.trim())) return i;
    }
    return -1;
  }

  static String? _creditHeaderSender(List<OcrLine> lines) {
    final idx = _creditHeaderFromIndex(lines);
    if (idx < 0) return null;
    final match = RegExp(r'^from\s+(.+)$', caseSensitive: false).firstMatch(lines[idx].text.trim());
    return match?.group(1)?.trim();
  }

  static bool _isCreditHeaderFromLine(String line) {
    if (RegExp(r'^from:\s*', caseSensitive: false).hasMatch(line)) return false;
    final match = RegExp(r'^from\s+(.+)$', caseSensitive: false).firstMatch(line);
    if (match == null) return false;
    final name = match.group(1)!.trim();
    if (name.length < 2) return false;
    if (name.contains('@') || name.contains('(')) return false;
    if (RegExp(
      r'\bbank\b|\bsbi\b|\bhdfc\b|\baxis\b|\bicici\b',
      caseSensitive: false,
    ).hasMatch(name)) {
      return false;
    }
    return true;
  }

  static String? _headerDisplayMerchant(List<OcrLine> lines) {
    final completedIdx = _lineIndex(lines, _completed);
    final headerEnd = completedIdx >= 0 ? completedIdx : lines.length;
    for (var i = 0; i < headerEnd; i++) {
      final name = lines[i].text.trim();
      if (!_isValidMerchantName(name)) continue;
      if (_isCreditHeaderFromLine(name)) continue;
      if (_youPaid.hasMatch(name)) continue;
      if (lineLooksLikeAmount(name)) continue;
      if (ReceiptTextUtils.looksLikeTimeLine(name)) continue;
      return name;
    }
    return null;
  }

  static bool _isValidMerchantName(String name) {
    if (name.length < 2 || name.length > 80) return false;
    if (name.contains('@')) return false;
    if (RegExp(r'^google\s+pay\b', caseSensitive: false).hasMatch(name)) return false;
    if (_skipAmountLine.hasMatch(name)) return false;
    return true;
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
      if (_isCreditHeaderFromLine(trimmed)) continue;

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
