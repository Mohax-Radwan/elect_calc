import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart' show CancelToken;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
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
  static const listeningTitle = 'بسمعك...';
  static const listeningHint = 'قول قراءة العداد';
  static const stop = 'إيقاف';
  static const localeFallback =
      'اللغة العربية مش متاحة للتعرف على الصوت في جهازك، بنستخدم لغة الجهاز.';
  static const voicePermission =
      'محتاجين إذن الميكروفون عشان نسمعك. فعّله من إعدادات الجهاز > التطبيقات > الأذونات > الميكروفون، وبعدين جرّب تاني.';
  static const voiceUnavailable =
      'خدمة التعرف على الصوت مش متاحة على جهازك. اتأكد إن تطبيق Google (أو خدمات الكلام من Google) متثبّت ومحدّث، وإنك مش على محاكي من غير خدمة صوت.';
  static const voiceNothingHeard =
      'مسمعتش كلام واضح. قرّب من الميكروفون وجرّب تاني.';
  static const voiceNetwork =
      'التعرف على الصوت محتاج إنترنت. اتأكد من الاتصال وجرّب تاني.';
  static const voiceLanguage =
      'اللغة العربية مش متاحة للتعرف على الصوت. نزّلها من إعدادات الجهاز (Google > خدمات الكلام) وجرّب تاني.';
  static const voiceBusy = 'الخدمة مشغولة دلوقتي. جرّب تاني بعد شوية.';
  static const voiceUnknown = 'حصل خطأ في التعرف على الصوت. جرّب تاني.';

  static String didntUnderstand(String heard) =>
      'مفهمتش رقم من الكلام (سمعت: "$heard"). جرّب تقول الأرقام واحد واحد.';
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
  // الصوت: نافذة الاستماع (_VoiceListeningDialog) هي اللي بتدير الجلسة،
  // وهنا بنستقبل النتيجة النهائية بس ونحطها في الحقل.
  // ---------------------------------------------------------------
  Future<void> _startVoiceInput() async {
    final outcome = await showDialog<_VoiceOutcome>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => const _VoiceListeningDialog(),
    );
    if (outcome == null || !mounted) return; // اليوزر لغى

    final error = outcome.error;
    if (error != null) {
      await _showVoiceError(error);
      return;
    }

    final heard = outcome.text ?? '';
    final extracted = InputAssistUtils.extractNumericValue(heard);
    if (extracted.isEmpty) {
      final choice = await _showMessageDialog(
        title: _Msg.noticeTitle,
        message: _Msg.didntUnderstand(heard),
        actions: const [
          _DialogAction(_Msg.ok, 'ok'),
          _DialogAction(_Msg.retry, 'retry'),
        ],
      );
      if (choice == 'retry' && mounted) await _startVoiceInput();
      return;
    }

    // النتيجة النهائية بس. اليوزر يقدر يعدّل الرقم بعدها
    widget.controller.text = extracted;
  }

  Future<void> _showVoiceError(_VoiceError error) async {
    String message;
    var canRetry = true;
    switch (error) {
      case _VoiceError.permission:
        message = _Msg.voicePermission;
        canRetry = false;
      case _VoiceError.unavailable:
        message = _Msg.voiceUnavailable;
        canRetry = false;
      case _VoiceError.language:
        message = _Msg.voiceLanguage;
        canRetry = false;
      case _VoiceError.nothingHeard:
        message = _Msg.voiceNothingHeard;
      case _VoiceError.network:
        message = _Msg.voiceNetwork;
      case _VoiceError.busy:
        message = _Msg.voiceBusy;
      case _VoiceError.unknown:
        message = _Msg.voiceUnknown;
    }

    final choice = await _showMessageDialog(
      title: _Msg.errorTitle,
      message: message,
      actions: canRetry
          ? const [
              _DialogAction(_Msg.ok, 'ok'),
              _DialogAction(_Msg.retry, 'retry'),
            ]
          : const [],
    );
    if (choice == 'retry' && mounted) await _startVoiceInput();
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
          icon: const Icon(Icons.mic_none, color: Colors.teal),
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

// =====================================================================
// الصوت: جلسة الاستماع
// =====================================================================

enum _VoiceError {
  permission,
  unavailable,
  nothingHeard,
  network,
  language,
  busy,
  unknown,
}

/// نتيجة جلسة الصوت: إما نص مسموع أو سبب فشل
class _VoiceOutcome {
  final String? text;
  final _VoiceError? error;

  const _VoiceOutcome.text(this.text) : error = null;
  const _VoiceOutcome.error(this.error) : text = null;
}

/// SpeechToText بيرجّع نفس الـ instance كل مرة (singleton) وبيفضل فاكر أول
/// callbacks اتبعتوله. عشان كده بنبعتله callbacks ثابتة بتحوّل للنافذة الحالية.
class _SpeechHub {
  static final SpeechToText speech = SpeechToText();
  static void Function(SpeechRecognitionError)? onError;
  static void Function(String)? onStatus;

  static Future<bool> ensureInitialized() => speech.initialize(
    onError: (e) => onError?.call(e),
    onStatus: (s) => onStatus?.call(s),
    debugLogging: kDebugMode,
  );
}

/// نافذة "بسمعك...": بتعرض النص المسموع لحظيًا، وبتتقفل لوحدها لما الكلام يخلص.
class _VoiceListeningDialog extends StatefulWidget {
  const _VoiceListeningDialog();

  @override
  State<_VoiceListeningDialog> createState() => _VoiceListeningDialogState();
}

class _VoiceListeningDialogState extends State<_VoiceListeningDialog> {
  final SpeechToText _speech = _SpeechHub.speech;
  String _words = '';
  bool _localeFallback = false;
  bool _finished = false;
  bool _sawListening = false;
  Timer? _finishTimer;

  @override
  void initState() {
    super.initState();
    _SpeechHub.onError = _onError;
    _SpeechHub.onStatus = _onStatus;
    _start();
  }

  @override
  void dispose() {
    _finishTimer?.cancel();
    if (_SpeechHub.onError == _onError) _SpeechHub.onError = null;
    if (_SpeechHub.onStatus == _onStatus) _SpeechHub.onStatus = null;
    _speech.cancel();
    super.dispose();
  }

  static String _norm(String id) => id.replaceAll('-', '_').toLowerCase();

  /// بنفضّل ar_EG، وبعدها أي ar_*، وبعدها لغة الجهاز
  Future<String?> _pickLocale() async {
    try {
      final locales = await _speech.locales();
      for (final l in locales) {
        if (_norm(l.localeId) == 'ar_eg') return l.localeId;
      }
      for (final l in locales) {
        if (_norm(l.localeId).startsWith('ar')) return l.localeId;
      }
      _localeFallback = true;
      return (await _speech.systemLocale())?.localeId;
    } catch (e) {
      debugPrint('speech locales error: $e');
      return null;
    }
  }

  Future<void> _start() async {
    var available = false;
    try {
      available = await _SpeechHub.ensureInitialized();
    } catch (e) {
      debugPrint('speech initialize error: $e');
    }
    if (!mounted || _finished) return;

    if (!available) {
      // السبب: إما الإذن اترفض، أو مفيش خدمة تعرف على الصوت على الجهاز
      final hasPermission = await _speech.hasPermission;
      debugPrint(
        'speech unavailable. hasPermission=$hasPermission, '
        'lastError=${_speech.lastError?.errorMsg}',
      );
      _finish(
        _VoiceOutcome.error(
          hasPermission ? _VoiceError.unavailable : _VoiceError.permission,
        ),
      );
      return;
    }

    final locale = await _pickLocale();
    if (!mounted || _finished) return;
    setState(() {});

    try {
      await _speech.listen(
        onResult: _onResult,
        // الحدين دول أقصى حد، وممكن بعض الأجهزة تتجاهلهم
        listenFor: const Duration(seconds: 20),
        pauseFor: const Duration(seconds: 3),
        localeId: locale,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
        ),
      );
    } catch (e) {
      debugPrint('speech listen error: $e');
      _finish(const _VoiceOutcome.error(_VoiceError.unknown));
    }
  }

  void _onResult(SpeechRecognitionResult result) {
    if (!mounted || _finished) return;
    setState(() => _words = result.recognizedWords);
    if (result.finalResult) _finishWithWords();
  }

  void _onStatus(String status) {
    debugPrint('speech status: $status');
    if (status == 'listening') {
      _sawListening = true;
      _finishTimer?.cancel();
      return;
    }
    // حالات done/notListening اللي قبل ما الاستماع يبدأ مبتتحسبش
    if (!_sawListening) return;
    if (status == 'done' || status == 'notListening') {
      // بنستنى شوية عشان النتيجة النهائية ممكن توصل بعد الحالة
      _scheduleFinish(const Duration(milliseconds: 700));
    }
  }

  void _onError(SpeechRecognitionError error) {
    debugPrint(
      'speech error: ${error.errorMsg}, permanent: ${error.permanent}',
    );
    if (_finished) return;
    final kind = _classify(error.errorMsg);
    // لو لسه سامعين كلام قبل الخطأ (مثلاً timeout) نستخدمه
    if (kind == _VoiceError.nothingHeard && _words.trim().isNotEmpty) {
      _finishWithWords();
      return;
    }
    _finish(_VoiceOutcome.error(kind));
  }

  _VoiceError _classify(String msg) {
    final m = msg.toLowerCase();
    if (m.contains('permission')) return _VoiceError.permission;
    if (m.contains('no_match') || m.contains('speech_timeout')) {
      return _VoiceError.nothingHeard;
    }
    if (m.contains('network') || m.contains('server_disconnected')) {
      return _VoiceError.network;
    }
    if (m.contains('language')) return _VoiceError.language;
    if (m.contains('too_many_requests') || m.contains('busy')) {
      return _VoiceError.busy;
    }
    return _VoiceError.unknown;
  }

  void _scheduleFinish(Duration after) {
    _finishTimer?.cancel();
    _finishTimer = Timer(after, _finishWithWords);
  }

  void _finishWithWords() {
    final text = _words.trim();
    _finish(
      text.isEmpty
          ? const _VoiceOutcome.error(_VoiceError.nothingHeard)
          : _VoiceOutcome.text(text),
    );
  }

  void _finish(_VoiceOutcome outcome) {
    if (_finished) return;
    _finished = true;
    _finishTimer?.cancel();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop(outcome);
  }

  /// زرار "إيقاف": بنوقف التسجيل ونستنى النتيجة النهائية لحظة قبل ما نقفل
  Future<void> _onStopPressed() async {
    await _speech.stop();
    _scheduleFinish(const Duration(milliseconds: 1500));
  }

  void _onCancelPressed() {
    if (_finished) return;
    _finished = true;
    _finishTimer?.cancel();
    _speech.cancel();
    Navigator.of(context, rootNavigator: true).pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.mic, color: Colors.red),
            SizedBox(width: 8),
            Text(_Msg.listeningTitle),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(_Msg.listeningHint),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _words.isEmpty ? '...' : _words,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (_localeFallback) ...[
              const SizedBox(height: 8),
              const Text(
                _Msg.localeFallback,
                style: TextStyle(fontSize: 12, height: 1.4),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _onCancelPressed,
            child: const Text(_Msg.cancel),
          ),
          FilledButton(
            onPressed: _onStopPressed,
            child: const Text(_Msg.stop),
          ),
        ],
      ),
    );
  }
}