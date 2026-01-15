// lib/Services/CallNavigator.dart
import 'dart:convert';

import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whats_up/Pages/Call/MeetingPage.dart';
import 'package:whats_up/Model/MeetingDetail.dart';

class CallNavigator extends GetxService {
  static const String _pendingMeetingKey = 'pending_meeting';
  
  Future<void> savePendingMeeting(Map<String, dynamic> meetingData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingMeetingKey, jsonEncode(meetingData));
    print('💾 Saved pending meeting to SharedPreferences');
  }
  
  Future<Map<String, dynamic>?> getPendingMeeting() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString(_pendingMeetingKey);
    if (data != null) {
      print('📂 Retrieved pending meeting from SharedPreferences');
      return jsonDecode(data);
    }
    return null;
  }
  
  Future<void> clearPendingMeeting() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingMeetingKey);
    print('🧹 Cleared pending meeting');
  }
  
  Future<void> navigateToMeeting({
    required String meetingId,
    required String hostName,
    required String hostId,
    bool isInitiator = false,
  }) async {
    try {
      print('🚀 Navigating to meeting: $meetingId');
      
      final meetingDetail = Meetingdetail(
        hostId: hostId,
        hostName: hostName,
        id: meetingId,
      );
      
      // Dùng Get.offAll với predicate để đảm bảo chỉ có một MeetingPage
      Get.offAll(
        () => MeetingPage(
          meetingDetail: meetingDetail,
          meetingId: meetingId,
          name: hostName,
          isInitiator: isInitiator,
        ),
        predicate: (route) => route.isFirst, // Chỉ giữ route đầu tiên
        transition: Transition.cupertino,
        duration: Duration(milliseconds: 300),
      );
      
      await clearPendingMeeting();
      print('✅ Navigation completed');
      
    } catch (e) {
      print('❌ Navigation error: $e');
    }
  }
}