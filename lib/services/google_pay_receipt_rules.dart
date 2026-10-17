import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_amount_resolver.dart';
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
/// ## SPENT sample (debit, shared receipt)
/// ```
/// To 0203                  ← header display name (masked)
/// ₹50,000                  ← amount (₹ is a small superscript glyph)
/// Pay again
/// Completed
/// 24 Sept 2026, 2:22 pm
/// State Bank of India 4938
/// UPI transaction ID
/// 626706628708
/// To: AROHA TECHNOLOGIES   ← merchant
/// From: PUNUGOTI … (State Bank of India) ← payer (you)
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
        final toMatch = RegExp(r'^to\b:?\s*(.+)$', caseSensitive: false).firstMatch(trimmed);
        if (toMatch == null) continue;
        final name = toMatch.group(1)!.trim();
        if (_isValidMerchantName(name)) return name;
      }
    }

    return _headerDisplayMerchant(lines);
  }

  /// G11–G18: Amount from the header (above "Completed").
  static AmountResolution strictAmount(List<OcrLine> lines, TransactionType type) {
    final completedIdx = _lineIndex(lines, _completed);
    final headerEnd = completedIdx >= 0 ? completedIdx : lines.length;
    if (headerEnd <= 0) return AmountResolution.none;

    final List<OcrLine> zoneLines;
    if (type == TransactionType.credit) {
      final fromIdx = _creditHeaderFromIndex(lines);
      if (fromIdx < 0) return AmountResolution.none;
      final start = fromIdx + 1;
      if (start >= headerEnd) return AmountResolution.none;
      zoneLines = lines.sublist(start, headerEnd);
    } else {
      zoneLines = lines.sublist(0, headerEnd);
    }

    return ReceiptAmountResolver.resolve(
      zoneLines.where((l) {
        final t = l.text.trim();
        return !_skipAmountLine.hasMatch(t) && !_isCreditHeaderFromLine(t);
      }).toList(),
    );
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
    if (ReceiptAmountResolver.readLine(
      OcrLine(text: trimmed, height: 0, top: 0, lineIndex: 0),
    ).isNotEmpty) {
      return true;
    }
    return RegExp(r'^[\d,]+(?:\.\d{1,2})?$').hasMatch(trimmed);
  }
}
