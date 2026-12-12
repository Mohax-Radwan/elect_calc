import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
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
}

/// كل نصوص رسائل الـ OCR والصوت في مكان واحد (عشان تتحوّل لـ tr() بسهولة)
class _Msg {
  _Msg._();

  // أزرار
  static const ok = 'تمام';
  static const retry = 'حاول تاني';
  static const retakePhoto = 'صوّر تاني';
  static const typeManually = 'هكتب الرقم بنفسي';
  static const cancel = 'إلغاء';

  // عناوين
  static const noticeTitle = 'تنبيه';
  static const errorTitle = 'حصلت مشكلة';
  static const slowTitle = 'الأمر أخد وقت';
  static const pickReadingTitle = 'اختر رقم قراءة العداد';

  // تحميل
  static const scanning = 'جاري قراءة العداد...';

  // OCR
  static const slowBody =
      'قراءة الصورة أخدت وقت أطول من المعتاد. تحب تحاول تاني ولا تكتب الرقم بنفسك؟';
  static const noNumbers =
      'مقدرناش نلاقي أرقام واضحة في الصورة. جرّب تصوّر العداد من قريب وبإضاءة كويسة.';
  static const noInternet = 'مفيش اتصال بالإنترنت. اتأكد من النت وحاول تاني.';
  static const missingKey =
      'ميزة قراءة العداد بالصورة مش متظبطة (مفتاح الخدمة ناقص).';
  static const keyProblem =
      'في مشكلة في مفتاح خدمة قراءة الصور. راجع إعداد المفتاح.';
  static const tooManyRequests =
      'الخدمة مشغولة دلوقتي (عدد الطلبات كتر). جرّب تاني بعد شوية.';
  static const serverDown = 'خدمة قراءة الصور مش متاحة دلوقتي. جرّب تاني بعد شوية.';
  static const serverError = 'حصل خطأ من خدمة قراءة الصور. جرّب تاني.';
  static const unknownError = 'حصل خطأ غير متوقع أثناء قراءة الصورة. جرّب تاني.';
  static const pickFailed =
      'مقدرناش نفتح الكاميرا أو المعرض. اتأكد إن التطبيق معاه الإذن المطلوب.';

  // الصوت
  static const speechUnavailable = 'خدمة التعرف على الصوت غير متاحة حالياً';
}

/// زرار في نافذة الرسالة: [value] هي اللي بترجع لما اليوزر يضغط عليه
class _DialogAction {
  final String label;
  final String value;

  const _DialogAction(this.label, this.value);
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
  /// أطول ضلع للصورة قبل الإرسال (بالبكسل) وجودة الـ JPEG.
  /// أصغر = أسرع. لو الأرقام الصغيرة مبقتش بتتقري زوّدهم (مثلاً 1280 و 80).
  static const int _ocrMaxSide = 1024;
  static const int _ocrJpegQuality = 70;

  final SpeechToText _speech = SpeechToText();
  bool _isListening = false;

  // ---------------------------------------------------------------
  // نافذة الرسائل (الدالة الوحيدة اللي بتعرض أخطاء الـ OCR والصوت)
  // بتتعرض بـ useRootNavigator عشان تظهر فوق الـ Bottom Sheet.
  // آخر زرار في القايمة هو الأساسي. من غير actions بيظهر زرار "تمام" بس.
  // بترجّع value الزرار اللي اتضغط (أو null لو النافذة اتقفلت بطريقة تانية).
  // ---------------------------------------------------------------
  Future<String?> _showMessageDialog({
    required String title,
    required String message,
    List<_DialogAction> actions = const [],
  }) async {
    if (!mounted) return null;
    final list = actions.isEmpty
        ? const [_DialogAction(_Msg.ok, 'ok')]
        : actions;

    return showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message, style: const TextStyle(height: 1.5)),
        actions: [
          for (var i = 0; i < list.length; i++)
            i == list.length - 1
                ? FilledButton(
                    onPressed: () =>
                        Navigator.of(ctx, rootNavigator: true).pop(list[i].value),
                    child: Text(list[i].label),
                  )
                : TextButton(
                    onPressed: () =>
                        Navigator.of(ctx, rootNavigator: true).pop(list[i].value),
                    child: Text(list[i].label),
                  ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------
  // الصوت
  // ---------------------------------------------------------------
  Future<void> _startVoiceInput() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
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
      await _showMessageDialog(
        title: _Msg.noticeTitle,
        message: _Msg.speechUnavailable,
      );
      return;
    }

    if (!mounted) return;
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

  // ---------------------------------------------------------------
  // الـ OCR
  // ---------------------------------------------------------------
  Future<void> _scanImageWithOcr(ImageSource source) async {
    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: _ocrMaxSide.toDouble(),
        maxHeight: _ocrMaxSide.toDouble(),
        imageQuality: _ocrJpegQuality,
      );
    } catch (_) {
      await _showMessageDialog(
        title: _Msg.errorTitle,
        message: _Msg.pickFailed,
      );
      return;
    }
    if (picked == null || !mounted) return;

    await _runOcr(File(picked.path), source);
  }

  String _messageFor(OcrException e) {
    switch (e.type) {
      case OcrErrorType.missingKey:
        return _Msg.missingKey;
      case OcrErrorType.badKey:
        return _Msg.keyProblem;
      case OcrErrorType.noInternet:
        return _Msg.noInternet;
      case OcrErrorType.server:
        final code = e.statusCode ?? 0;
        if (code == 401 || code == 403) return _Msg.keyProblem;
        if (code == 429) return _Msg.tooManyRequests;
        if (code >= 500) return _Msg.serverDown;
        return _Msg.serverError;
      case OcrErrorType.timeout:
      case OcrErrorType.cancelled:
      case OcrErrorType.unknown:
        return _Msg.unknownError;
    }
  }

  /// بتبعت الصورة للـ OCR مع Dialog تحميل فيه زرار إلغاء.
  /// لو الطلب عدّى 20 ثانية بنوقفه ونسأل اليوزر يحاول تاني أو يكتب بنفسه.
  Future<void> _runOcr(File file, ImageSource source) async {
    final token = CancelToken();
    var loadingClosed = false; // بنغيّرها فورًا قبل أي pop عشان منقفلش مرتين

    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            content: const Row(
              children: [
                SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                SizedBox(width: 20),
                Expanded(child: Text(_Msg.scanning)),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  loadingClosed = true;
                  token.cancel('user');
                  Navigator.of(ctx, rootNavigator: true).pop();
                },
                child: const Text(_Msg.cancel),
              ),
            ],
          ),
        ),
      ),
    );

    List<String>? numbers;
    OcrException? failure;
    var slow = false;

    try {
      numbers = await GeminiOcrService.extractMeterNumbers(
        file,
        cancelToken: token,
      ).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      token.cancel('slow');
      slow = true;
    } on OcrException catch (e) {
      failure = e;
    } catch (_) {
      failure = const OcrException(OcrErrorType.unknown);
    } finally {
      if (!loadingClosed && mounted) {
        loadingClosed = true;
        Navigator.of(context, rootNavigator: true).pop();
      }
    }

    if (!mounted) return;

    // اليوزر ضغط إلغاء
    if (failure?.type == OcrErrorType.cancelled) return;

    // الطلب أخد وقت (إما عدّى 20 ثانية أو timeout من الشبكة)
    if (slow || failure?.type == OcrErrorType.timeout) {
      final choice = await _showMessageDialog(
        title: _Msg.slowTitle,
        message: _Msg.slowBody,
        actions: const [
          _DialogAction(_Msg.typeManually, 'manual'),
          _DialogAction(_Msg.retry, 'retry'),
        ],
      );
      if (choice == 'retry' && mounted) await _runOcr(file, source);
      return;
    }

    if (failure != null) {
      final canRetry =
          failure.type != OcrErrorType.missingKey &&
          failure.type != OcrErrorType.badKey;
      final choice = await _showMessageDialog(
        title: _Msg.errorTitle,
        message: _messageFor(failure),
        actions: canRetry
            ? const [
                _DialogAction(_Msg.ok, 'ok'),
                _DialogAction(_Msg.retry, 'retry'),
              ]
            : const [],
      );
      if (choice == 'retry' && mounted) await _runOcr(file, source);
      return;
    }

    final found = numbers ?? const <String>[];

    if (found.isEmpty) {
      final choice = await _showMessageDialog(
        title: _Msg.noticeTitle,
        message: _Msg.noNumbers,
        actions: const [
          _DialogAction(_Msg.typeManually, 'manual'),
          _DialogAction(_Msg.retakePhoto, 'retake'),
        ],
      );
      if (choice == 'retake' && mounted) await _scanImageWithOcr(source);
      return;
    }

    if (found.length == 1) {
      widget.controller.text = found.first;
      return;
    }

    final selected = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text(_Msg.pickReadingTitle),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: found
              .map(
                (numStr) => ActionChip(
                  label: Text(
                    numStr,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () =>
                      Navigator.of(ctx, rootNavigator: true).pop(numStr),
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
          IconButton(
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