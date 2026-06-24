import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'ocr_line_extractor.dart';
import 'receipt_parse_logger.dart';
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
    if (!await file.exists()) {
      ReceiptParseLogger.warn('Image file not found: $imagePath');
      return plainTextDocument('');
    }

    ReceiptParseLogger.info('Running ML Kit on ${file.path}');
    final inputImage = InputImage.fromFile(file);
    final result = await _recognizer.processImage(inputImage);
    final document = OcrLineExtractor.fromRecognizedText(result);
    ReceiptParseLogger.logOcrDocument(document);
    return document;
  }

  Future<ReceiptParseResult?> parseReceiptImage(String imagePath) async {
    ReceiptParseLogger.logShareStarted(imagePath);
    final document = await extractDocument(imagePath);
    if (document.fullText.trim().isEmpty) {
      ReceiptParseLogger.logParseFailed(reason: 'ML Kit returned empty text');
      return ReceiptParseResult(
        rawOcrText: '',
        confidence: 0,
      );
    }

    final parsed = ReceiptParser.parseDocument(document);
    final result = parsed ??
        ReceiptParseResult(
          rawOcrText: document.fullText,
          confidence: 0,
        );
    ReceiptParseLogger.logFinalResult(result);
    return result;
  }

  void dispose() {
    _recognizer.close();
  }
}
