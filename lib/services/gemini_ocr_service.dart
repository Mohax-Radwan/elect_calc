import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import '../core/constants/api_keys.dart';

/// أنواع أخطاء الـ OCR (الواجهة بتحوّلها لرسائل واضحة للمستخدم)
enum OcrErrorType {
  missingKey,
  badKey,
  timeout,
  noInternet,
  server,
  cancelled,
  unknown,
}

class OcrException implements Exception {
  final OcrErrorType type;

  /// كود HTTP لو الخطأ جاي من السيرفر
  final int? statusCode;

  /// تفاصيل تقنية للـ debug بس (متتعرضش للمستخدم)
  final String? details;

  const OcrException(this.type, {this.statusCode, this.details});

  @override
  String toString() =>
      'OcrException($type, status: $statusCode, details: $details)';
}

class GeminiOcrService {
  /// المفتاح موجود في core/constants/api_keys.dart (الملف ده في .gitignore)
  static const String _apiKey = ApiKeys.geminiApiKey;

  /// موديل Flash-Lite: أسرع وأرخص، وبيفكّر بأقل مستوى افتراضيًا (MINIMAL).
  /// لو الـ log طلّع خطأ 404 للموديل، ارجع لـ 'gemini-3.5-flash' (بيشتغل بنفس الإعدادات).
  static const String _model = 'gemini-3.5-flash-lite';

  /// مستوى التفكير: minimal أسرع، ومناسب لاستخراج أرقام من صورة.
  /// (متحطش thinkingBudget معاه: الموديل بيرجّع خطأ لو الاتنين اتبعتوا)
  static const String _thinkingLevel = 'minimal';

  /// دقة معالجة الصورة. MEDIUM توازن كويس بين السرعة وقراءة الأرقام الصغيرة.
  /// لو لسه بطيء جرّب MEDIA_RESOLUTION_LOW (بس ممكن تقل دقة الأرقام الصغيرة).
  static const String _mediaResolution = 'MEDIA_RESOLUTION_MEDIUM';

  /// الرد الحقيقي أقل من 30 توكن. الحد ده هامش أمان.
  static const int _maxOutputTokens = 128;

  static const String _prompt =
      'صورة عداد كهرباء. استخرج قراءة العداد الأساسية (أرقام الشاشة أو العجلات) '
      'وأي أرقام أخرى واضحة محتملة كقراءة. تجاهل الرقم التسلسلي والموديل. '
      'الأرقام فقط بالإنجليزية (0-9) والأرجح أولاً.';

  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://generativelanguage.googleapis.com/v1beta/',
      // التايم أوت الكلي (20 ثانية) في الواجهة. دي حدود أقصر للشبكة نفسها
      connectTimeout: const Duration(seconds: 8),
      sendTimeout: const Duration(seconds: 12),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': _apiKey,
      },
    ),
  );

  static String _mimeType(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return 'image/png';
    if (p.endsWith('.webp')) return 'image/webp';
    if (p.endsWith('.heic')) return 'image/heic';
    return 'image/jpeg';
  }

  /// بترجع قائمة أرقام محتملة (الأرجح أولاً)
  /// [cancelToken] بيخلّي الواجهة تقدر تلغي الطلب (زرار إلغاء).
  static Future<List<String>> extractMeterNumbers(
    File image, {
    CancelToken? cancelToken,
  }) async {
    if (_apiKey.isEmpty || _apiKey == 'PUT_YOUR_KEY_HERE') {
      throw const OcrException(
        OcrErrorType.missingKey,
        details: 'مفتاح Gemini غير مضبوط في core/constants/api_keys.dart',
      );
    }

    final bytes = await image.readAsBytes();
    final stopwatch = Stopwatch()..start();

    try {
      final response = await _dio.post(
        'models/$_model:generateContent',
        cancelToken: cancelToken,
        data: {
          'contents': [
            {
              'parts': [
                {'text': _prompt},
                {
                  'inline_data': {
                    'mime_type': _mimeType(image.path),
                    'data': base64Encode(bytes),
                  },
                },
              ],
            },
          ],
          'generationConfig': {
            // temperature متشالة: موديلات Flash-Lite بتتجاهلها
            'maxOutputTokens': _maxOutputTokens,
            'mediaResolution': _mediaResolution,
            'thinkingConfig': {'thinkingLevel': _thinkingLevel},
            'responseMimeType': 'application/json',
            'responseSchema': {
              'type': 'OBJECT',
              'properties': {
                'readings': {
                  'type': 'ARRAY',
                  'maxItems': 4,
                  'items': {'type': 'STRING'},
                },
              },
              'required': ['readings'],
            },
          },
        },
      );

      final data = response.data as Map<String, dynamic>;
      if (kDebugMode) {
        // وقت الطلب + حجم الصورة + عدد التوكنز (thoughtsTokenCount المفروض صفر أو صغير)
        debugPrint(
          'OCR: ${stopwatch.elapsedMilliseconds} ms, '
          'image ${bytes.length ~/ 1024} KB, model $_model, '
          'usage ${data['usageMetadata']}',
        );
      }
      final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
      if (text == null) return [];

      final parsed = jsonDecode(text as String) as Map<String, dynamic>;
      final list = (parsed['readings'] as List?) ?? [];

      return list
          .map((e) => e.toString().replaceAll(RegExp(r'[^0-9.]'), ''))
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) {
        throw const OcrException(OcrErrorType.cancelled);
      }
      final code = e.response?.statusCode;
      if (code != null) {
        final body = '${e.response?.data}';
        debugPrint('Gemini error $code (${stopwatch.elapsedMilliseconds} ms): $body');
        // Gemini بيرجّع 400 لما المفتاح غلط، فبنفرّقه عن باقي أخطاء الطلب
        if ((code == 400 || code == 401 || code == 403) &&
            (body.contains('API key') || body.contains('API_KEY'))) {
          throw OcrException(
            OcrErrorType.badKey,
            statusCode: code,
            details: body,
          );
        }
        throw OcrException(
          OcrErrorType.server,
          statusCode: code,
          details: '${e.response?.data}',
        );
      }
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          throw OcrException(OcrErrorType.timeout, details: e.message);
        case DioExceptionType.connectionError:
          throw OcrException(OcrErrorType.noInternet, details: e.message);
        default:
          if (e.error is SocketException) {
            throw OcrException(OcrErrorType.noInternet, details: e.message);
          }
          throw OcrException(OcrErrorType.unknown, details: e.message);
      }
    }
  }
}