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
      if (ReceiptTextUtils.amountFromLine(name) != null) continue;
      if (_transferDetails.hasMatch(name)) break;
      if (name.length >= 2 && name.length <= 60) return name;
    }
    return null;
  }

  /// R8–R15: Amount from header zone, then footer zone, then banking-name glue.
  static double? strictAmount(List<OcrLine> lines, TransactionType type) {
    final headerMarker = _hasLoneRupeeMarkerInHeader(lines);
    final anchorIdx = type == TransactionType.credit
        ? _lineIndex(lines, _receivedFrom)
        : _lineIndex(lines, _paidTo);
    final endIdx = _headerEndIndex(lines);

    if (anchorIdx >= 0 && endIdx > anchorIdx) {
      final header = _pickFromZone(
        lines,
        startAfter: anchorIdx,
        endBefore: endIdx,
        headerMarker: headerMarker,
      );
      if (header != null) return header;
    }

    final footerAnchor = type == TransactionType.credit ? _creditedTo : _debitedFrom;
    final footer = _pickFromFooter(lines, footerAnchor, headerMarker: headerMarker);
    if (footer != null) return footer;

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

  /// Header starts after "Transaction Successful" / timestamp block.
  static int _headerStartIndex(List<OcrLine> lines) {
    for (var i = 0; i < lines.length; i++) {
      final t = lines[i].text.trim();
      if (_receivedFrom.hasMatch(t) || _paidTo.hasMatch(t)) return i;
    }
    return 0;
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

  static double? _pickFromZone(
    List<OcrLine> lines, {
    required int startAfter,
    required int endBefore,
    required bool headerMarker,
  }) {
    if (endBefore <= 0) return null;
    final start = (startAfter + 1).clamp(0, lines.length);
    final end = endBefore.clamp(0, lines.length);
    if (start >= end) return null;

    final zone = lines.sublist(start, end);
    return _bestAmountFromLines(zone, headerMarker: headerMarker);
  }

  /// R10–R13: Footer amount after Credited to / Debited from (includes bottom of receipt).
  static double? _pickFromFooter(
    List<OcrLine> lines,
    RegExp anchor, {
    required bool headerMarker,
  }) {
    final anchorIdx = _lineIndex(lines, anchor);
    if (anchorIdx < 0) return null;

    final footerLines = <OcrLine>[];
    for (var i = anchorIdx + 1; i < lines.length; i++) {
      footerLines.add(lines[i]);
    }

    return _bestAmountFromLines(footerLines, headerMarker: headerMarker);
  }

  static double? _bestAmountFromLines(
    List<OcrLine> lines, {
    required bool headerMarker,
  }) {
    final seen = <double>{};
    double? best;
    var bestHeight = -1.0;

    for (final line in lines) {
      final trimmed = line.text.trim();
      if (trimmed.isEmpty || _skipAmountLine.hasMatch(trimmed)) continue;
      if (ReceiptTextUtils.isBareReferenceNumber(trimmed)) continue;
      if (_loneRupeeMarker.hasMatch(trimmed)) continue;

      final amount = _parseAmountLine(trimmed, stripLeadingDigit: headerMarker);
      if (amount == null || amount <= 0) continue;
      if (seen.contains(amount)) continue;
      seen.add(amount);

      if (line.height > bestHeight) {
        bestHeight = line.height;
        best = amount;
      }
    }
    return best;
  }

  /// R11–R12: Parse amount; strip misread ₹ prefix (letter or leading 7).
  static double? _parseAmountLine(String line, {required bool stripLeadingDigit}) {
    final direct = ReceiptTextUtils.amountFromLine(line) ??
        ReceiptTextUtils.ocrMisreadAmountFromLine(line);
    if (direct != null) return direct;

    final solo = RegExp(r'^(\d{1,6}(?:\.\d{1,2})?)$').firstMatch(line.trim());
    if (solo != null) {
      var digits = solo.group(1)!;
      if (stripLeadingDigit && digits.length >= 3 && digits.startsWith('7')) {
        final stripped = digits.substring(1);
        final strippedValue = ReceiptTextUtils.parseAmount(stripped);
        if (strippedValue != null) return strippedValue;
      }
      return ReceiptTextUtils.parseAmount(digits);
    }
    return null;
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
