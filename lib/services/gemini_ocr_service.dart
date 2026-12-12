import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../core/constants/api_keys.dart';

/// أنواع أخطاء الـ OCR (الواجهة بتحوّلها لرسائل واضحة للمستخدم)
enum OcrErrorType { missingKey, timeout, noInternet, server, cancelled, unknown }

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

  // موديل stable ومتاح دلوقتي. لو عايز أحدث: gemini-3.6-flash أو gemini-3.7-flash
  static const String _model = 'gemini-3.5-flash';

  static const String _prompt =
      'هذه صورة لعداد كهرباء. استخرج قراءة العداد الأساسية (الأرقام المعروضة على الشاشة أو العجلات) '
      'وأي أرقام أخرى واضحة قد تكون قراءة. تجاهل الرقم التسلسلي للعداد وأرقام الموديل. '
      'رجّع الأرقام فقط بالإنجليزية (0-9) بدون أي مسافات، والأكثر احتمالاً كقراءة أولاً.';

  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: 'https://generativelanguage.googleapis.com/v1beta/',
      connectTimeout: const Duration(seconds: 15),
      sendTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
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
            'temperature': 0,
            'responseMimeType': 'application/json',
            'responseSchema': {
              'type': 'OBJECT',
              'properties': {
                'readings': {
                  'type': 'ARRAY',
                  'items': {'type': 'STRING'},
                },
              },
              'required': ['readings'],
            },
          },
        },
      );

      final data = response.data as Map<String, dynamic>;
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
        debugPrint('Gemini error $code: ${e.response?.data}');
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