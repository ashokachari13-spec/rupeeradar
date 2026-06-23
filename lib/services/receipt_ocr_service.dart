import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_line_extractor.dart';
import 'receipt_parse_result.dart';
import 'receipt_parser.dart';

class ReceiptOcrService {
  ReceiptOcrService._();
  static final ReceiptOcrService instance = ReceiptOcrService._();

  final _recognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> extractTextFromImage(String imagePath) async {
    final doc = await extractDocument(imagePath);
    return doc.fullText;
  }

  Future<OcrDocument> extractDocument(String imagePath) async {
    final file = File(imagePath);
    if (!await file.exists()) return plainTextDocument('');

    final inputImage = InputImage.fromFile(file);
    final result = await _recognizer.processImage(inputImage);
    return OcrLineExtractor.fromRecognizedText(result);
  }

  Future<ReceiptParseResult?> parseReceiptImage(String imagePath) async {
    final document = await extractDocument(imagePath);
    if (document.fullText.trim().isEmpty) {
      return ReceiptParseResult(
        rawOcrText: '',
        confidence: 0,
      );
    }

    return ReceiptParser.parseDocument(document) ??
        ReceiptParseResult(
          rawOcrText: document.fullText,
          confidence: 0,
        );
  }

  void dispose() {
    _recognizer.close();
  }
}
