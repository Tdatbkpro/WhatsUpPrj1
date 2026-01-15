import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class NetworkService {
  static const String _serverUrlKey = 'server_url';
  
  // Kiểm tra ping đơn giản
  static Future<bool> checkPing(String url) async {
    try {
      // Lấy hostname từ URL
      String host;
      if (url.contains('://')) {
        final uri = Uri.parse(url);
        host = uri.host;
      } else {
        host = url.split('/')[0];
      }
      
      // Kiểm tra kết nối
      final result = await InternetAddress.lookup(host)
          .timeout(const Duration(seconds: 3));
          
      return result.isNotEmpty;
    } catch (e) {
      print('❌ Ping failed: $e');
      return false;
    }
  }
  
  // Kiểm tra server thực sự hoạt động
  static Future<bool> checkServerAlive(String url) async {
    try {
      // Chuẩn hóa URL
      String normalizedUrl = url;
      if (!url.endsWith('/')) {
        normalizedUrl = '$url/';
      }
      
      // Thử kết nối HTTP với timeout ngắn
      final response = await http.get(
        Uri.parse(normalizedUrl),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 5));
      
      print('🔍 Server response: ${response.statusCode}');
      
      // Chấp nhận bất kỳ status code nào (200, 404, 500 đều OK)
      // Quan trọng là server phản hồi, không timeout
      return true;
    } catch (e) {
      print('❌ Server check failed: $e');
      return false;
    }
  }
  
  // Kiểm tra kết nối tổng thể
  static Future<bool> checkConnection(String url) async {
    try {
      print('🔍 Step 1: Kiểm tra ping đến server...');
      final canPing = await checkPing(url);
      
      if (!canPing) {
        print('❌ Không thể ping đến server');
        return false;
      }
      
      print('✅ Ping thành công');
      print('🔍 Step 2: Kiểm tra server hoạt động...');
      
      // Delay một chút trước khi kiểm tra HTTP
      await Future.delayed(const Duration(milliseconds: 500));
      
      final isServerAlive = await checkServerAlive(url);
      
      if (isServerAlive) {
        print('✅ Server hoạt động bình thường');
        return true;
      } else {
        print('❌ Server không phản hồi HTTP');
        return false;
      }
    } catch (e) {
      print('❌ Lỗi kiểm tra kết nối: $e');
      return false;
    }
  }
  
  static Future<String?> getServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_serverUrlKey);
  }
  
  static Future<void> saveServerUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, url);
  }
  
  static Future<bool> hasConfiguredServer() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_serverUrlKey);
  }
}