import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'ipc_service.dart';

class LoginService {
  /// Generate QR code key for login
  static Future<Map<String, dynamic>?> generateQrKey(String provider) async {
    try {
      final response = await IpcService.instance.get('/api/$provider/login/qr-key');
      if (response != null && response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'key': data['data']['key'] ?? data['data']['unikey'],
          'qrUrl': data['data']['qrUrl'] ?? data['data']['qrurl'],
        };
      }
      return null;
    } catch (e) {
      debugPrint('Error generating QR key: $e');
      return null;
    }
  }

  /// Check QR code login status
  static Future<Map<String, dynamic>?> checkQrStatus(String provider, String key) async {
    try {
      final response = await IpcService.instance.get('/api/$provider/login/qr-check?key=$key');
      if (response != null && response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'code': data['code'] ?? data['status'],
          'message': data['message'] ?? data['msg'],
          'data': data['profile'] ?? data['data'],
        };
      }
      return null;
    } catch (e) {
      debugPrint('Error checking QR status: $e');
      return null;
    }
  }

  /// Get user profile
  static Future<Map<String, dynamic>?> getUserProfile(String provider) async {
    try {
      final response = await IpcService.instance.get('/api/$provider/user/profile');
      if (response != null && response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['data'] ?? data['profile'];
      }
      return null;
    } catch (e) {
      debugPrint('Error getting user profile: $e');
      return null;
    }
  }

  /// Logout
  static Future<bool> logout(String provider) async {
    try {
      final response = await IpcService.instance.get('/api/$provider/login/logout');
      return response != null && response.statusCode == 200;
    } catch (e) {
      debugPrint('Error logging out: $e');
      return false;
    }
  }
}