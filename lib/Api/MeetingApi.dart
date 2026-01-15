import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:whats_up/Controller/ProfileController.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Model/MeetingDetail.dart';
import 'package:whats_up/Services/NetworkService.dart';

class MeetingApiService {
  static String? _serverUrl;
  
  // Lấy server URL một lần và cache lại
  static Future<String> getServerUrl() async {
    if (_serverUrl == null) {
      _serverUrl = await NetworkService.getServerUrl();
      if (_serverUrl == null) {
        throw Exception('Server URL chưa được cấu hình');
      }
    }
    return _serverUrl!;
  }
  
  // Lấy meeting API URL
  static Future<String> getMeetingApiUrl() async {
    final serverUrl = await getServerUrl();
    return "$serverUrl/api/meeting";
  }
}

final client = http.Client();

Future<Map<String, dynamic>?> startMeeting() async {
  try {
    final FirebaseAuth _auth = FirebaseAuth.instance;
    final Profilecontroller profilecontroller = Get.put(Profilecontroller());
    
    // Lấy meeting API URL
    final MEETING_API_URL = await MeetingApiService.getMeetingApiUrl();
    
    Map<String, String> requestHeaders = {
      'Content-Type': 'application/json'
    };
    
    var userId = _auth.currentUser!.uid;
    final userInfo = await profilecontroller.getUserById(userId);
    
    var response = await client.post(
      Uri.parse('$MEETING_API_URL/start'),
      headers: requestHeaders,
      body: jsonEncode({
        'hostId': userId,
        'hostName': userInfo!.name 
      })
    );
    
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      print('Meeting started: $data'); // Debug
      return {
        'meetingId': data['data']['_id'] ?? data['data']['id'],
        'hostId': data['data']['hostId'],
        'hostName': data['data']['hostName'],
      };
    } else {
      print('Error starting meeting: ${response.statusCode} - ${response.body}');
      return null;
    }
  } catch (e) {
    print('Exception starting meeting: $e');
    return null;
  }
}

Future<Map<String, dynamic>?> joinMeeting(String meetingId) async {
  try {
    final FirebaseAuth _auth = FirebaseAuth.instance;
    final Profilecontroller profilecontroller = Get.put(Profilecontroller());
    
    // Lấy meeting API URL
    final MEETING_API_URL = await MeetingApiService.getMeetingApiUrl();
    
    String userId;
    String userName;
    
    if (_auth.currentUser != null) {
      userId = _auth.currentUser!.uid;
      final userInfo = await profilecontroller.getUserById(userId);
      userName = userInfo?.name ?? 'User';
    } else {
      // Tạo guest user an toàn
      userId = "guest-${DateTime.now().millisecondsSinceEpoch}";
      userName = "Guest User";
    }
    
    Map<String, String> requestHeaders = {
      'Content-Type': 'application/json'
    };
    
    print('🔄 Joining meeting: $meetingId as user: $userId');
    
    var res = await http.post(
      Uri.parse('$MEETING_API_URL/join'),
      headers: requestHeaders,
      body: jsonEncode({
        'meetingId': meetingId,
        'userId': userId,
        'name': userName,
      })
    ).timeout(const Duration(seconds: 10));
    
    print('Join meeting response: ${res.statusCode}');
    
    if (res.statusCode >= 200 && res.statusCode < 400) {
      final result = jsonDecode(res.body);
      print('✅ Joined meeting successfully');
      return result;
    } else {
      print('❌ Join meeting failed: ${res.statusCode} - ${res.body}');
      return null;
    }
  } catch (e) {
    print('🔴 EXCEPTION in joinMeeting: $e');
    print('   - Error type: ${e.runtimeType}');
    return null;
  }
}

Future<List<dynamic>?> getAllMeetingUsers(String meetingId) async {
  try {
    // Lấy meeting API URL
    final MEETING_API_URL = await MeetingApiService.getMeetingApiUrl();
    
    var res = await http.get(Uri.parse('$MEETING_API_URL/get?meetingId=$meetingId'));
    
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      return data['data'];
    }
    return null;
  } catch (e) {
    print('Error getting meeting users: $e');
    return null;
  }
}

Future<void> sendCallPushNotification(
  User receiver, 
  User caller, 
  String callId, 
  String type, 
  String meetingId
) async {
  try {
    // Lấy meeting API URL
    final MEETING_API_URL = await MeetingApiService.getMeetingApiUrl();
    
    print('📤 Sending call notification to: ${receiver.name}');
    print('🔍 Receiver ID: ${receiver.id}');
    print('🔍 Caller ID: ${caller.id}');
    print('🔍 Meeting ID: $meetingId');
    
    final apiUrl = '$MEETING_API_URL/send-call-notification';
    print('🔍 API URL: $apiUrl');
    
    final requestBody = {
      'receiverId': receiver.id,
      'callId': callId,
      'callerName': caller.name ?? 'Người gọi',
      'callerId': caller.id,
      'type': type,
      'meetingId': meetingId,
    };
    
    print('🔍 Request body: $requestBody');

    final response = await http.post(
      Uri.parse(apiUrl),
      headers: {
        'Content-Type': 'application/json',
      },
      body: jsonEncode(requestBody),
    );

    print('🔍 Response status: ${response.statusCode}');
    print('🔍 Response body: ${response.body}');

    if (response.statusCode == 200) {
      print('✅ Call notification sent successfully');
    } else {
      print('❌ Failed to send call notification: ${response.statusCode}');
      print('❌ Response: ${response.body}');
    }
    
  } catch (e) {
    print('❌ Error sending call notification: $e');
    print('❌ Error stack: ${e.toString()}');
  }
}