import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// A line of OCR text with spatial metadata from ML Kit bounding boxes.
class OcrLine {
  const OcrLine({
    required this.text,
    required this.height,
    required this.top,
    required this.lineIndex,
  });

  final String text;
  final double height;
  final double top;
  final int lineIndex;
}

/// Structured OCR output used by [ReceiptParser] for amount detection.
class OcrDocument {
  const OcrDocument({
    required this.fullText,
    required this.lines,
  });

  final String fullText;
  final List<OcrLine> lines;

  double get maxLineHeight =>
      lines.isEmpty ? 0 : lines.map((l) => l.height).reduce((a, b) => a > b ? a : b);
}

class OcrLineExtractor {
  static OcrDocument fromRecognizedText(RecognizedText recognizedText) {
    final lines = <OcrLine>[];
    var lineIndex = 0;

    for (final block in recognizedText.blocks) {
      for (final line in block.lines) {
        final text = line.text.trim();
        if (text.isEmpty) continue;

        final box = line.boundingBox;
        lines.add(
          OcrLine(
            text: text,
            height: box.height.toDouble(),
            top: box.top.toDouble(),
            lineIndex: lineIndex++,
          ),
        );
      }
    }

    lines.sort((a, b) => a.top.compareTo(b.top));
    return OcrDocument(
      fullText: recognizedText.text,
      lines: lines,
    );
  }
}

/// Fallback when only plain text is available (no bounding boxes).
OcrDocument plainTextDocument(String text) {
  final rawLines = text.split(RegExp(r'\r?\n'));
  final lines = <OcrLine>[];
  for (var i = 0; i < rawLines.length; i++) {
    final line = rawLines[i].trim();
    if (line.isEmpty) continue;
    lines.add(OcrLine(text: line, height: 16, top: i * 20.0, lineIndex: i));
  }
  return OcrDocument(fullText: text, lines: lines);
}
