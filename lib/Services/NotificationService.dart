// services/notification_service.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import 'package:whats_up/Model/NotificationModel.dart';
import 'package:whats_up/Services/NetworkService.dart';
import 'package:whats_up/Services/ServerConfigPage.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  String? _serverUrl;
  
  Future<void> initialize() async {
    try {
      print('🔔 Initializing Notification Service...');
      
      // Request permission
      await _fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: true,
        provisional: false,
        sound: true,
      );
      
      // Get FCM token
      await _setupFCMToken();
      
      // Setup listeners
      _setupFCMListeners();
      
      print('✅ Notification Service initialized');
    } catch (e) {
      print('❌ Error initializing Notification Service: $e');
    }
  }
  
  Future<void> _setupFCMToken() async {
    try {
      final token = await _fcm.getToken();
      if (token != null) {
        print('📱 FCM Token: $token');
        
        // Save to user document
        final userId = _auth.currentUser?.uid;
        if (userId != null) {
          await _firestore.collection('user').doc(userId).update({
            'fcmToken': token,
            'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
      
      // Listen for token refresh
      _fcm.onTokenRefresh.listen((newToken) async {
        print('🔄 FCM Token refreshed: $newToken');
        final userId = _auth.currentUser?.uid;
        if (userId != null) {
          await _firestore.collection('user').doc(userId).update({
            'fcmToken': newToken,
          });
        }
      });
    } catch (e) {
      print('❌ Error setting up FCM token: $e');
    }
  }
  
  void _setupFCMListeners() {
    // App is in foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📱 FCM Message (foreground): ${message.data}');
      _handleNotification(message);
    });
    
    // App is in background, opened from notification
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('📱 App opened from notification: ${message.data}');
      _handleNotification(message, openedFromBackground: true);
    });
    
    // App was terminated, opened from notification
    FirebaseMessaging.instance.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        print('📱 App opened from terminated state: ${message.data}');
        _handleNotification(message, openedFromBackground: true);
      }
    });
  }
  
  void _handleNotification(RemoteMessage message, {bool openedFromBackground = false}) {
    try {
      final data = message.data;
      final type = data['type'];
      
      print('📦 Handling notification type: $type');
      
      switch (type) {
        case 'friend_request':
          _handleFriendRequestNotification(data, openedFromBackground);
          break;
        case 'friend_request_accepted':
          _handleFriendRequestAcceptedNotification(data, openedFromBackground);
          break;
        case 'incoming_call':
          _handleIncomingCallNotification(data, openedFromBackground);
          break;
        default:
          print('Unknown notification type: $type');
      }
    } catch (e) {
      print('❌ Error handling notification: $e');
    }
  }
  
  void _handleFriendRequestNotification(Map<String, dynamic> data, bool openedFromBackground) {
    final notification = AppNotification(
      id: data['notification_id'] ?? UniqueKey().toString(),
      type: 'friend_request',
      title: data['title'] ?? 'Yêu cầu kết bạn',
      body: data['body'] ?? '',
      senderId: data['senderId'],
      senderName: data['senderName'],
      senderAvatar: data['senderAvatar'],
      timestamp: DateTime.now(),
    );
    
    // Save to Firestore
    _saveNotification(notification);
    
    // Show in-app notification if needed
    if (openedFromBackground) {
      _navigateToFriendRequests();
    }
  }
  
  void _handleFriendRequestAcceptedNotification(Map<String, dynamic> data, bool openedFromBackground) {
    final notification = AppNotification(
      id: data['notification_id'] ?? UniqueKey().toString(),
      type: 'friend_request_accepted',
      title: data['title'] ?? 'Yêu cầu kết bạn được chấp nhận',
      body: data['body'] ?? '',
      senderId: data['responsetorId'],
      senderName: data['responsetorName'],
      senderAvatar: data['responsetorAvatar'],
      timestamp: DateTime.now(),
    );
    
    _saveNotification(notification);
  }
  
  void _handleIncomingCallNotification(Map<String, dynamic> data, bool openedFromBackground) {
    // This will be handled by CallController and CallKit
    print('📞 Incoming call notification received');
    
    final notification = AppNotification(
      id: data['call_id'] ?? UniqueKey().toString(),
      type: 'call_incoming',
      title: data['title'] ?? 'Cuộc gọi đến',
      body: data['body'] ?? '',
      senderId: data['callerId'],
      senderName: data['callerName'],
      callId: data['call_id'],
      meetingId: data['meeting_id'],
      timestamp: DateTime.now(),
    );
    
    _saveNotification(notification);
  }
  
  Future<void> _saveNotification(AppNotification notification) async {
    try {
      final userId = _auth.currentUser?.uid;
      if (userId == null) return;
      
      await _firestore
          .collection('notification')
          .doc(userId)
          .collection('user_notifications')
          .doc(notification.id)
          .set(notification.toJson());
      
      print('✅ Notification saved to Firestore');
    } catch (e) {
      print('❌ Error saving notification: $e');
    }
  }
  
  Future<void> sendNotification({
  required String targetUserId,
  required AppNotification notification,
}) async {
  try {
    print('📤 Sending notification to: $targetUserId');
    
    // 1. Get target user's FCM token
    final userDoc = await _firestore.collection('user').doc(targetUserId).get();
    if (!userDoc.exists) {
      print('❌ User not found: $targetUserId');
      return;
    }
    
    final userData = userDoc.data() as Map<String, dynamic>;
    final fcmToken = userData['fcmToken'] as String?;
    
    if (fcmToken == null || fcmToken.isEmpty) {
      print('⚠️ User has no FCM token, saving notification only');
      await _saveNotificationToUser(targetUserId, notification);
      return;
    }
    
    // 2. Prepare payload
    final serverPayload = {
      'targetFCMToken': fcmToken,
      'notification': {
        'id': notification.id,
        'type': notification.type,
        'title': notification.title,
        'body': notification.body,
        'senderId': notification.senderId,
        'senderName': notification.senderName,
        'senderAvatar': notification.senderAvatar,
        'receiverId': notification.receiverId,
        'callId': notification.callId,
        'meetingId': notification.meetingId,
        'groupId': notification.groupId,
        'timestamp': notification.timestamp.millisecondsSinceEpoch,
        'isRead': notification.isRead,
        'isDelivered': notification.isDelivered,
        'extraData': notification.extraData,
      },
    };
    
    // 3. Send to server
    final serverUrl = await _getServerUrl();
    print('🌐 Sending to: $serverUrl/api/send-notification');
    
    final response = await http.post(
      Uri.parse('$serverUrl/api/send-notification'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(serverPayload),
    );
    
    print('📡 Server response: ${response.statusCode}');
    
    if (response.statusCode == 200) {
      print('✅ FCM notification sent successfully');
      notification.isDelivered = true;
      
      final responseData = jsonDecode(response.body);
      print('📦 Response: ${responseData['message']}');
    } else {
      print('❌ Server error: ${response.statusCode}');
      print('Response body: ${response.body}');
    }
    
    // 4. Save notification to receiver's collection
    await _saveNotificationToUser(targetUserId, notification);
    
  } catch (e) {
    print('❌ Error sending notification: $e');
    print('🔍 Stack trace: ${e.toString()}');
  }
}
  
  Future<void> _saveNotificationToUser(String userId, AppNotification notification) async {
    try {
      await _firestore
          .collection('notification')
          .doc(userId)
          .collection('user_notifications')
          .doc(notification.id)
          .set(notification.toJson());
    } catch (e) {
      print('❌ Error saving notification to user: $e');
    }
  }
  
  Future<String> _getServerUrl() async {
    final serverUrl = await NetworkService.getServerUrl();
    return serverUrl!;
  }
  
  // Get user notifications stream
  Stream<List<AppNotification>> getUserNotifications() {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return Stream.value([]);
    
    return _firestore
        .collection('notification')
        .doc(userId)
        .collection('user_notifications')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => AppNotification.fromJson(doc.data()))
            .toList());
  }
  
  Future<int> getUnreadCount() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return 0;
    
    try {
      final snapshot = await _firestore
          .collection('notification')
          .doc(userId)
          .collection('user_notifications')
          .where('isRead', isEqualTo: false)
          .count()
          .get();
      
      return snapshot.count ?? 0;
    } catch (e) {
      print('❌ Error getting unread count: $e');
      return 0;
    }
  }
  
  Future<void> markAsRead(String notificationId) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    try {
      await _firestore
          .collection('notification')
          .doc(userId)
          .collection('user_notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      print('❌ Error marking as read: $e');
    }
  }
  
  Future<void> markAllAsRead() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    
    try {
      final batch = _firestore.batch();
      final notifications = await _firestore
          .collection('notification')
          .doc(userId)
          .collection('user_notifications')
          .where('isRead', isEqualTo: false)
          .get();
      
      for (final doc in notifications.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      
      await batch.commit();
    } catch (e) {
      print('❌ Error marking all as read: $e');
    }
  }
  
  void _navigateToFriendRequests() {
    // Get.to(() => FriendRequestsScreen());
  }
}