import 'package:shared_preferences/shared_preferences.dart';

class ServerConfigService {
  static const String _serverUrlKey = 'server_url';
  static const String _defaultServerUrl = 'https://larmqpyrdspdszkvenln.supabase.co';
  
  static Future<void> saveServerUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverUrlKey, url);
  }
  
  static Future<String> getServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_serverUrlKey) ?? _defaultServerUrl;
  }
  
  static Future<bool> hasConfiguredServer() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_serverUrlKey);
  }
  
  static Future<void> clearServerUrl() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_serverUrlKey);
  }
}