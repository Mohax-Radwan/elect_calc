import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import '../core/constants/api_keys.dart';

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
  static Future<List<String>> extractMeterNumbers(File image) async {
    if (_apiKey.isEmpty || _apiKey == 'PUT_YOUR_KEY_HERE') {
      throw Exception('مفتاح Gemini غير مضبوط في core/constants/api_keys.dart');
    }

    final bytes = await image.readAsBytes();

    try {
      final response = await _dio.post(
        'models/$_model:generateContent',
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
      final code = e.response?.statusCode;
      if (code != null) {
        throw Exception('Gemini error $code: ${e.response?.data}');
      }
      throw Exception('مشكلة في الاتصال بالإنترنت: ${e.message}');
    }
  }
}