import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class ApiService {
  static Future<Map<String, dynamic>> getJson(String action, [Map<String, String>? params]) async {
    final q = <String, String>{'action': action, ...?params};
    final uri = Uri.parse(ApiConfig.ajaxUrl).replace(queryParameters: q);
    final res = await http.get(uri).timeout(const Duration(seconds: 20));
    return _decode(res);
  }

  static Future<Map<String, dynamic>> postForm(String action, Map<String, String> body) async {
    final uri = Uri.parse('${ApiConfig.ajaxUrl}?action=$action');
    final res = await http.post(uri, body: body).timeout(const Duration(seconds: 25));
    return _decode(res);
  }

  static String platformSource() {
    try {
      if (Platform.isAndroid) return 'android_app';
      if (Platform.isIOS) return 'ios_app';
    } catch (_) {}
    return 'mobile_app';
  }

  static Map<String, dynamic> _decode(http.Response res) {
    try {
      final d = jsonDecode(res.body);
      if (d is Map<String, dynamic>) return d;
    } catch (_) {}
    return {'ok': false, 'msg': 'Server error (HTTP ${res.statusCode})'};
  }
}
