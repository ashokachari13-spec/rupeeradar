import '../models/transaction.dart';
import 'ocr_line_extractor.dart';
import 'receipt_amount_resolver.dart';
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
/// ## SENT sample (debit, person-to-person)
/// ```
/// Money Sent Successfully  ← type anchor
/// ₹3,000
/// Rupees Three Thousand Only
/// To: Shiak Anees Ul Haq   ← merchant (payee)
/// UPI ID: …@okicici
/// From: Punugoti …         ← payer (you), NOT merchant
/// State Bank Of India - 4938
/// UPI Ref No: 212195885424
/// 08:16 AM, 02 Aug 2026
/// ```
///
/// ## SPENT sample (debit, merchant)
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
  /// Debit headers: "Paid Successfully", "Money Sent Successfully", "Sent Successfully".
  static final _paidSuccessfully = RegExp(
    r'^(?:paid|(?:money\s+)?sent|payment)\s+success(?:ful(?:ly)?)?\b',
    caseSensitive: false,
  );
  static final _skipAmountLine = RegExp(
    r'rupees\s+.+\s+only|upi\s+ref|upi\s+id|upi_pay|powered|paytm\b|state\s+bank|'
    r'hdfc\s+bank|yes\s+bank|axis\s+bank|^\+?\d{10,}$|money\s+received|'
    r'success|^to:\s|^from:\s',
    caseSensitive: false,
  );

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

  /// P8–P15: Amount from the header card, cross-checked against
  /// "Rupees … Only" (OCR reads English words far more reliably than ₹).
  static AmountResolution strictAmount(
    List<OcrLine> lines,
    TransactionType type,
    String fullText,
  ) {
    final words = ReceiptAmountResolver.amountInWords(fullText);
    final anchor = type == TransactionType.credit ? _moneyReceived : _paidSuccessfully;
    final anchorIdx = _lineIndex(lines, anchor);
    if (anchorIdx < 0) return AmountResolution(amount: words, confirmed: words != null);

    final headerEnd = _headerEndIndex(lines);
    final start = anchorIdx + 1;
    final zone = start < headerEnd
        ? lines
            .sublist(start, headerEnd)
            .where((l) => !_skipAmountLine.hasMatch(l.text.trim()))
            .toList()
        : <OcrLine>[];

    return ReceiptAmountResolver.resolve(zone, wordsAmount: words);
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
    if (ReceiptAmountResolver.readLine(
      OcrLine(text: trimmed, height: 0, top: 0, lineIndex: 0),
    ).isNotEmpty) {
      return true;
    }
    return RegExp(r'^[\d,]+(?:\.\d{1,2})?$').hasMatch(trimmed);
  }
}
