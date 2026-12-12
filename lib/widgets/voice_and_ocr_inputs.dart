import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../services/gemini_ocr_service.dart';

class InputAssistUtils {
  /// تحويل الأرقام العربية (٠-٩) إلى أرقام إنجليزية (0-9) واستخراج القيمة الرقمية
  static String extractNumericValue(String rawText) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const englishDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

    String normalized = rawText;
    for (int i = 0; i < arabicDigits.length; i++) {
      normalized = normalized.replaceAll(arabicDigits[i], englishDigits[i]);
    }
    normalized = normalized.replaceAll(' ', '');

    final match = RegExp(r'\d+(\.\d+)?').firstMatch(normalized);
    return match?.group(0) ?? '';
  }

  /// استخراج جميع الأرقام المحتملة من النص المقروء بالـ OCR
  static List<String> extractAllNumbers(String rawText) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    const englishDigits = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

    String normalized = rawText;
    for (int i = 0; i < arabicDigits.length; i++) {
      normalized = normalized.replaceAll(arabicDigits[i], englishDigits[i]);
    }

    return RegExp(
      r'\d+(\.\d+)?',
    ).allMatches(normalized).map((m) => m.group(0)!).toSet().toList();
  }
}

class SmartInputSuffixButtons extends StatefulWidget {
  final TextEditingController controller;
  final bool enableOcr;

  const SmartInputSuffixButtons({
    super.key,
    required this.controller,
    this.enableOcr = true,
  });

  @override
  State<SmartInputSuffixButtons> createState() =>
      _SmartInputSuffixButtonsState();
}

class _SmartInputSuffixButtonsState extends State<SmartInputSuffixButtons> {
  final SpeechToText _speech = SpeechToText();
  bool _isListening = false;
  bool _isScanning = false;

  Future<void> _startVoiceInput() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    bool available = await _speech.initialize(
      onStatus: (status) {
        if (status == 'done' || status == 'notListening') {
          if (mounted) setState(() => _isListening = false);
        }
      },
      onError: (_) {
        if (mounted) setState(() => _isListening = false);
      },
    );

    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خدمة التعرف على الصوت غير متاحة حالياً'),
          ),
        );
      }
      return;
    }

    setState(() => _isListening = true);
    await _speech.listen(
      localeId: 'ar_EG',
      onResult: (result) {
        final extracted = InputAssistUtils.extractNumericValue(
          result.recognizedWords,
        );
        if (extracted.isNotEmpty) {
          widget.controller.text = extracted;
        }
      },
    );
  }
 Future<void> _scanImageWithOcr(ImageSource source) async {
  final picker = ImagePicker();
  final XFile? picked = await picker.pickImage(
    source: source,
    maxWidth: 1600,
    imageQuality: 85,
  );
  if (picked == null) return;

  setState(() => _isScanning = true);

  try {
    final numbers = await GeminiOcrService.extractMeterNumbers(
      File(picked.path),
    );

    if (!mounted) return;

    if (numbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لم يتم العثور على أرقام واضحة في الصورة'),
        ),
      );
    } else if (numbers.length == 1) {
      widget.controller.text = numbers.first;
    } else {
      final selected = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('اختر رقم قراءة العداد'),
          content: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: numbers
                .map(
                  (numStr) => ActionChip(
                    label: Text(
                      numStr,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: () => Navigator.pop(ctx, numStr),
                  ),
                )
                .toList(),
          ),
        ),
      );
      if (selected != null) {
        widget.controller.text = selected;
      }
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حدث خطأ أثناء قراءة الصورة: $e')),
      );
    }
  } finally {
    if (mounted) setState(() => _isScanning = false);
  }
}

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.teal),
              title: const Text('التقاط صورة للعداد بالكاميرا'),
              onTap: () {
                Navigator.pop(ctx);
                _scanImageWithOcr(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.teal),
              title: const Text('اختيار صورة من المعرض'),
              onTap: () {
                Navigator.pop(ctx);
                _scanImageWithOcr(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'إدخال بالصوت',
          icon: Icon(
            _isListening ? Icons.mic : Icons.mic_none,
            color: _isListening ? Colors.red : Colors.teal,
          ),
          onPressed: _startVoiceInput,
        ),
        if (widget.enableOcr)
          _isScanning
              ? const Padding(
                  padding: EdgeInsets.all(12.0),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: 'قراءة من صورة (OCR)',
                  icon: const Icon(
                    Icons.document_scanner_outlined,
                    color: Colors.teal,
                  ),
                  onPressed: _showImageSourceSheet,
                ),
      ],
    );
  }
}
