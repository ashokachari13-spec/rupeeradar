import 'ocr_line_extractor.dart';
import 'receipt_text_utils.dart';

/// How an amount reading was obtained — drives how much it is trusted.
enum AmountEvidence {
  /// "₹740", "Rs 90" — the currency glyph was recognised.
  currency,

  /// "F90", "?206", "T4" — ₹ misread as a single letter/symbol glued to digits.
  misreadPrefix,

  /// "7 2" — a lone 7 separated from the digits (₹ misread as 7, with a gap).
  spacedSeven,

  /// Bare digits with only one valid interpretation.
  bare,

  /// Bare digits that are also valid with the leading 7 stripped (or vice versa).
  ambiguousSeven,

  /// Bare digits whose grouping does not match how payment apps display amounts.
  ungrouped,

  /// "Rupees Five Thousand Only".
  words,
}

class AmountReading {
  const AmountReading({
    required this.value,
    required this.evidence,
    required this.line,
    this.partner,
    this.preferred = true,
  });

  final double value;
  final AmountEvidence evidence;
  final OcrLine line;

  /// The competing interpretation from the same OCR text (₹ dropped vs ₹ read as 7).
  final double? partner;

  /// For an ambiguous pair, whether this is the default interpretation.
  final bool preferred;
}

/// Final amount decision for a receipt, with any plausible alternatives the
/// user should be offered when OCR could not settle the value on its own.
class AmountResolution {
  const AmountResolution({
    this.amount,
    this.alternatives = const [],
    this.confirmed = false,
    this.note,
  });

  static const none = AmountResolution();

  final double? amount;
  final List<double> alternatives;

  /// Corroborated by an independent signal (₹ glyph, amount in words, …).
  final bool confirmed;
  final String? note;

  bool get isAmbiguous => alternatives.isNotEmpty;
}

/// Shared amount resolution for payment-app receipts.
///
/// ML Kit's Latin model does not reliably recognise ₹. On real receipts it is
/// read as ₹, dropped entirely ("740" for ₹740), read as 7 ("73,000" for
/// ₹3,000, "785" for ₹85) or read as a letter/symbol ("F90", "?206", "T4").
/// Indian payment apps always display amounts with Indian digit grouping
/// (₹1,000 / ₹50,000 / ₹1,00,000), which settles many of these cases:
/// "7740" can only be ₹740 and "750,000" can only be ₹50,000. When both
/// readings remain valid ("740" → ₹740 or ₹40) the result is flagged so the
/// user picks the right one instead of the parser silently guessing.
class ReceiptAmountResolver {
  ReceiptAmountResolver._();

  /// Indian display grouping: 5, 740, 1,000, 50,000, 1,00,000 (+ optional paise).
  static final _displayGrouping = RegExp(
    r'^(?:0|[1-9]\d{0,2}|[1-9]\d?(?:,\d{2})*,\d{3})(?:\.\d{1,2})?$',
  );

  static final _currencyAmount = RegExp(
    r'(?:^|[^a-z])(?:₹|rs\.?|inr)\s*(\d[\d,]*(?:\.\d{1,2})?)',
    caseSensitive: false,
  );
  static final _misreadPrefix = RegExp(r'^([A-WYZa-wyz?#*£€&|])\s?(\d[\d,]*(?:\.\d{1,2})?)$');
  static final _spacedSeven = RegExp(r'^7\s+(\d[\d,]*(?:\.\d{1,2})?)$');
  static final _bareNumber = RegExp(r'^(\d[\d,]*(?:\.\d{1,2})?)$');

  /// Lines that can never hold the receipt amount.
  static final _nonAmountLine = RegExp(
    r'@|•|·|\+91|^x{3,}|\bx{4,}|utr\b|ref\s*no|transaction\s+id|txn\s*id|'
    r'\b(?:jan|feb|mar|apr|may|jun|jul|aug|sept?|oct|nov|dec)\b|'
    r'\b(?:am|pm)\b|rupees\s|\bonly\b',
    caseSensitive: false,
  );

  static final _trailingBadge = RegExp(r'(?<=\d)\s+[@©®°○●◎✓✔✅☑*&Oo]{1,2}$');

  static final _sevenCommaShape = RegExp(r'^7\d,\d{3}(?:\.\d{1,2})?$');
  static final _sevenSingleDigit = RegExp(r'^7\d$');

  static bool isDisplayGrouped(String digits) => _displayGrouping.hasMatch(digits);

  static double? _value(String digits) {
    final v = double.tryParse(digits.replaceAll(',', ''));
    if (v == null || v <= 0 || v > 10000000) return null;
    return v;
  }

  /// All amount interpretations of one OCR line.
  static List<AmountReading> readLine(
    OcrLine line, {
    bool preferSevenAsRupee = false,
  }) {
    // Verified-badge / tick glyphs beside the amount ("₹5,000 ✓") are often
    // read as "@", "©" or "O" — drop them so the amount itself survives.
    final text = line.text.trim().replaceFirst(_trailingBadge, '');
    if (text.isEmpty) return const [];
    if (_nonAmountLine.hasMatch(text)) return const [];
    if (ReceiptTextUtils.isBareReferenceNumber(text)) return const [];
    if (ReceiptTextUtils.looksLikeTimeLine(text)) return const [];

    final currency = _currencyAmount.firstMatch(text);
    if (currency != null) {
      final digits = currency.group(1)!;
      final value = _value(digits);
      if (value == null) return const [];
      // "₹740" is unambiguous. A currency glyph followed by ungrouped digits
      // ("₹7740") still trusts the glyph but is treated as weaker.
      return [
        AmountReading(
          value: value,
          evidence: isDisplayGrouped(digits) ? AmountEvidence.currency : AmountEvidence.ungrouped,
          line: line,
        ),
      ];
    }

    final spaced = _spacedSeven.firstMatch(text);
    if (spaced != null) {
      final digits = spaced.group(1)!;
      final value = _value(digits);
      if (value != null && isDisplayGrouped(digits)) {
        return [AmountReading(value: value, evidence: AmountEvidence.spacedSeven, line: line)];
      }
    }

    final prefixed = _misreadPrefix.firstMatch(text);
    if (prefixed != null) {
      final digits = prefixed.group(2)!;
      final value = _value(digits);
      if (value != null && isDisplayGrouped(digits)) {
        return [AmountReading(value: value, evidence: AmountEvidence.misreadPrefix, line: line)];
      }
      return const [];
    }

    final bare = _bareNumber.firstMatch(text.replaceAll(' ', ''));
    if (bare == null) return const [];
    final digits = bare.group(1)!;
    return _readBareDigits(digits, line, preferSevenAsRupee: preferSevenAsRupee);
  }

  static List<AmountReading> _readBareDigits(
    String digits,
    OcrLine line, {
    required bool preferSevenAsRupee,
  }) {
    final asIsValue = _value(digits);
    final asIsValid = asIsValue != null && isDisplayGrouped(digits);

    double? strippedValue;
    if (digits.length >= 2 && digits.startsWith('7')) {
      final rest = digits.substring(1);
      if (!rest.startsWith(',') && isDisplayGrouped(rest)) {
        strippedValue = _value(rest);
      }
    }

    if (asIsValid && strippedValue != null) {
      final stripFirst = _preferStrip(digits, preferSevenAsRupee: preferSevenAsRupee);
      final primary = stripFirst ? strippedValue : asIsValue;
      final secondary = stripFirst ? asIsValue : strippedValue;
      return [
        AmountReading(
          value: primary,
          evidence: AmountEvidence.ambiguousSeven,
          line: line,
          partner: secondary,
        ),
        AmountReading(
          value: secondary,
          evidence: AmountEvidence.ambiguousSeven,
          line: line,
          partner: primary,
          preferred: false,
        ),
      ];
    }
    if (asIsValid) {
      return [AmountReading(value: asIsValue, evidence: AmountEvidence.bare, line: line)];
    }
    if (strippedValue != null) {
      // "7740" / "750,000": only valid with the leading 7 as a misread ₹.
      return [AmountReading(value: strippedValue, evidence: AmountEvidence.bare, line: line)];
    }
    if (asIsValue != null) {
      // Comma dropped by OCR, or a stray number — usable only as a last resort.
      if (!digits.contains(',') && _looksLikeYear(asIsValue)) return const [];
      return [AmountReading(value: asIsValue, evidence: AmountEvidence.ungrouped, line: line)];
    }
    return const [];
  }

  static bool _looksLikeYear(double v) => v == v.truncateToDouble() && v >= 1990 && v <= 2099;

  /// Which reading of an ambiguous leading 7 is the default (the other is
  /// still offered to the user). Derived from real device OCR samples:
  /// "73,000" for ₹3,000, "72" for ₹2, "785" for ₹85 on PhonePe receipt
  /// cards (logo marker present), but "740" for ₹740 on in-app screens.
  static bool _preferStrip(String digits, {required bool preferSevenAsRupee}) {
    if (_sevenCommaShape.hasMatch(digits)) return true;
    if (_sevenSingleDigit.hasMatch(digits)) return true;
    if (preferSevenAsRupee && digits.replaceAll(',', '').length == 3) return true;
    return false;
  }

  static double _evidenceScore(AmountEvidence evidence, {required bool primary}) {
    switch (evidence) {
      case AmountEvidence.currency:
        return 100;
      case AmountEvidence.misreadPrefix:
        return 80;
      case AmountEvidence.spacedSeven:
        return 75;
      case AmountEvidence.bare:
        return 70;
      case AmountEvidence.ambiguousSeven:
        return primary ? 55 : 45;
      case AmountEvidence.ungrouped:
        return 20;
      case AmountEvidence.words:
        return 120;
    }
  }

  static bool _isStrong(AmountEvidence e) =>
      e == AmountEvidence.currency ||
      e == AmountEvidence.misreadPrefix ||
      e == AmountEvidence.spacedSeven ||
      e == AmountEvidence.bare;

  /// Picks the receipt amount from [zone] (the lines where the app prints it).
  ///
  /// [wordsAmount] — value parsed from "Rupees … Only" (Paytm/BHIM); when
  /// present it is authoritative because OCR reads English words reliably.
  static AmountResolution resolve(
    List<OcrLine> zone, {
    double? wordsAmount,
    bool preferSevenAsRupee = false,
  }) {
    final readings = <AmountReading>[];
    for (final line in zone) {
      readings.addAll(readLine(line, preferSevenAsRupee: preferSevenAsRupee));
    }

    if (wordsAmount != null && wordsAmount > 0) {
      final matching = readings.any((r) => r.value == wordsAmount);
      if (matching || readings.isEmpty) {
        return AmountResolution(amount: wordsAmount, confirmed: true);
      }
      final digitBest = _rank(readings).first;
      return AmountResolution(
        amount: wordsAmount,
        alternatives: [digitBest.key],
        note: 'Amount in words (₹${_fmt(wordsAmount)}) differs from digits '
            '(₹${_fmt(digitBest.key)}) — please confirm',
      );
    }

    if (readings.isEmpty) return AmountResolution.none;

    final ranked = _rank(readings);
    final best = ranked.first.key;
    final bestScore = ranked.first.value;

    final alternatives = <double>{};
    final supporting = readings.where((r) => r.value == best).toList();
    final hasStrongSupport = supporting.any((r) => _isStrong(r.evidence));

    if (!hasStrongSupport) {
      for (final r in supporting) {
        if (r.partner != null && r.partner != best) alternatives.add(r.partner!);
      }
    }
    for (final entry in ranked.skip(1)) {
      if (entry.value >= bestScore * 0.8) alternatives.add(entry.key);
    }
    alternatives.remove(best);

    final onlyUngrouped = supporting.every((r) => r.evidence == AmountEvidence.ungrouped);
    String? note;
    if (alternatives.isNotEmpty) {
      final options = [best, ...alternatives].map((v) => '₹${_fmt(v)}').join(' or ');
      note = 'OCR could not read the ₹ symbol clearly — is it $options?';
    } else if (onlyUngrouped) {
      note = 'Amount read without ₹ symbol — please confirm';
    }

    return AmountResolution(
      amount: best,
      alternatives: alternatives.toList(),
      confirmed: hasStrongSupport && alternatives.isEmpty,
      note: note,
    );
  }

  static List<MapEntry<double, double>> _rank(List<AmountReading> readings) {
    final maxHeight = readings
        .map((r) => r.line.height)
        .fold<double>(0, (m, h) => h > m ? h : m);
    final scores = <double, double>{};
    for (final r in readings) {
      final heightBonus = maxHeight > 0 ? (r.line.height / maxHeight) * 40 : 0.0;
      scores[r.value] = (scores[r.value] ?? 0) +
          _evidenceScore(r.evidence, primary: r.preferred) +
          heightBonus;
    }
    final entries = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  static String _fmt(double v) =>
      v == v.truncateToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  // ---------------------------------------------------------------------------
  // Amount in words ("Rupees Five Thousand Two Hundred and Fifty Only")
  // ---------------------------------------------------------------------------

  static const _units = {
    'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6,
    'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11, 'twelve': 12,
    'thirteen': 13, 'fourteen': 14, 'fifteen': 15, 'sixteen': 16,
    'seventeen': 17, 'eighteen': 18, 'nineteen': 19, 'twenty': 20,
    'thirty': 30, 'forty': 40, 'fourty': 40, 'fifty': 50, 'sixty': 60,
    'seventy': 70, 'eighty': 80, 'ninety': 90,
  };

  static const _scales = {
    'thousand': 1000,
    'lakh': 100000, 'lakhs': 100000, 'lac': 100000, 'lacs': 100000,
    'crore': 10000000, 'crores': 10000000,
  };

  /// Parses "Rupees … Only" anywhere in [text]. Returns null when absent or
  /// when any word is unrecognised (garbled OCR must not produce a number).
  static double? amountInWords(String text) {
    final match = RegExp(
      r'rupees?\s+([a-z\s\-]+?)\s+only\b',
      caseSensitive: false,
    ).firstMatch(text.replaceAll(RegExp(r'\s+'), ' '));
    if (match == null) return null;

    var phrase = match.group(1)!.toLowerCase().trim();
    var paise = 0;
    final paiseMatch = RegExp(r'^(.*?)\s+and\s+([a-z\s\-]+?)\s+paise$').firstMatch(phrase);
    if (paiseMatch != null) {
      phrase = paiseMatch.group(1)!;
      final p = _wordsToNumber(paiseMatch.group(2)!);
      if (p == null || p >= 100) return null;
      paise = p;
    }

    final rupees = _wordsToNumber(phrase);
    if (rupees == null) return null;
    final total = rupees + paise / 100;
    return total > 0 ? total : null;
  }

  static int? _wordsToNumber(String phrase) {
    final tokens = phrase
        .split(RegExp(r'[\s\-]+'))
        .where((t) => t.isNotEmpty && t != 'and')
        .toList();
    if (tokens.isEmpty) return null;

    var total = 0;
    var current = 0;
    for (final token in tokens) {
      final unit = _units[token];
      if (unit != null) {
        current += unit;
        continue;
      }
      if (token == 'hundred') {
        current = (current == 0 ? 1 : current) * 100;
        continue;
      }
      final scale = _scales[token];
      if (scale != null) {
        total += (current == 0 ? 1 : current) * scale;
        current = 0;
        continue;
      }
      return null;
    }
    return total + current;
  }
}
