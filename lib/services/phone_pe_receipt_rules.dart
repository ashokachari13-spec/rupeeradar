import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_amount_resolver.dart';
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
/// R                      ← PhonePe logo (पे) read as R — receipt-card layout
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
      if (_lineIsAmountCandidate(name)) continue;
      if (_transferDetails.hasMatch(name)) break;
      if (name.length >= 2 && name.length <= 60) return name;
    }
    return null;
  }

  /// R8–R15: Amount from the header row (beside the name) and the
  /// debited-from / credited-to row — PhonePe prints it in both places.
  static AmountResolution strictAmount(List<OcrLine> lines, TransactionType type) {
    final logoMarker = _hasLogoMarkerInHeader(lines);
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
      zoneLines.addAll(
        lines.sublist(footerIdx + 1).where((l) => !_skipAmountLine.hasMatch(l.text.trim())),
      );
    }

    // No fallback that guesses digits out of names: "Mr Poondla Murali1" is a
    // real banking name, not ₹1. A missing amount is left for the user.
    return ReceiptAmountResolver.resolve(zoneLines, preferSevenAsRupee: logoMarker);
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

  /// R12: a lone "R"/"Rs" above the Paid/Received anchor is the PhonePe logo
  /// on shared receipt cards. On that layout ML Kit reads ₹ as 7 ("785" for ₹85).
  static bool _hasLogoMarkerInHeader(List<OcrLine> lines) {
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
