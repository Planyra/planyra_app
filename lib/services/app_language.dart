import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AppLanguage extends ChangeNotifier {
  Map<String, String> translations = {};

  String translate(String key, String original) {
    if (!enabled || language == 'de') {
      return original;
    }

    return translations[key] ?? original;
  }

  bool enabled = false;
  String language = 'de';
  bool isRtl = false;

  List<Map<String, dynamic>> availableLanguages = [];

  bool _disposed = false;
  int _requestId = 0;
  int? _languageWriteRequest;

  TextDirection get textDirection =>
      isRtl ? TextDirection.rtl : TextDirection.ltr;

  Map<String, String> headers(String token) => {
    'Authorization': 'Bearer $token',
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  void applyPayload(Map<String, dynamic> data) {
    if (_disposed) return;

    enabled = data['multilingual_enabled'] == true;

    language = enabled ? (data['preferred_language'] ?? 'de').toString() : 'de';

    isRtl = enabled && data['is_rtl'] == true;

    availableLanguages = (data['available_languages'] as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    final rawTranslations = data['translations'];

    translations = enabled && rawTranslations is Map
        ? rawTranslations.map(
            (key, value) => MapEntry(key.toString(), value.toString()),
          )
        : {};

    notifyListeners();
  }

  Future<void> load({required String baseUrl, required String token}) async {
    if (_disposed || _languageWriteRequest != null) return;

    final requestId = ++_requestId;

    try {
      final response = await http
          .get(Uri.parse('$baseUrl/language'), headers: headers(token))
          .timeout(const Duration(seconds: 10));

      if (_disposed || requestId != _requestId) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data is Map) {
          applyPayload(Map<String, dynamic>.from(data));
          return;
        }
      }

      if (response.statusCode == 401 ||
          response.statusCode == 403 ||
          response.statusCode == 404) {
        reset();
      }
    } catch (_) {
      // Preserve the last confirmed language during
      // temporary network failures.
    }
  }

  Future<bool> changeLanguage({
    required String baseUrl,
    required String token,
    required String code,
  }) async {
    if (_disposed || !enabled || _languageWriteRequest != null) {
      return false;
    }

    final requestId = ++_requestId;
    _languageWriteRequest = requestId;

    try {
      final response = await http
          .patch(
            Uri.parse('$baseUrl/language'),
            headers: headers(token),
            body: jsonEncode({'language': code}),
          )
          .timeout(const Duration(seconds: 10));

      if (_disposed || requestId != _requestId) return false;

      if (response.statusCode == 401 ||
          response.statusCode == 403 ||
          response.statusCode == 404) {
        reset();
        return false;
      }

      if (response.statusCode != 200) return false;

      final data = jsonDecode(response.body);

      if (data is! Map) return false;

      applyPayload(Map<String, dynamic>.from(data));

      return true;
    } catch (_) {
      return false;
    } finally {
      if (_languageWriteRequest == requestId) {
        _languageWriteRequest = null;
      }
    }
  }

  void reset() {
    if (_disposed) return;

    _requestId++;
    _languageWriteRequest = null;

    enabled = false;
    language = 'de';
    isRtl = false;
    availableLanguages = [];
    translations = {};

    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}
