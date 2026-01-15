import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/entities/android_params.dart';
import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/entities/ios_params.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whats_up/Controller/CallController.dart';
import 'package:whats_up/Controller/ContactController.dart';
import 'package:whats_up/Model/MeetingDetail.dart';
import 'package:whats_up/Pages/Call/MeetingPage.dart';

class FCMService extends GetxService {
  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  // Biến quản lý trạng thái
  bool _isInitialized = false;
  StreamSubscription? _notificationSubscription;
  
  // ⭐⭐⭐ BIẾN QUẢN LÝ NOTIFICATION
  static bool _isShowingCallNotification = false;
  static String? _currentCallId;
  static Timer? _notificationTimer;
  
  // ⭐⭐⭐ BIẾN MỚI ĐỂ XỬ LÝ BACKGROUND
  static bool _appInForeground = false;
  static Completer<void>? _appInitializationCompleter;
  static final Map<String, Map<String, dynamic>> pendingCalls = {};
  
  @override
  Future<void> onInit() async {
    super.onInit();
    await initialize();
  }
  
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      print('🚀 Initializing FCM Service...');
      
      // 1. Request permission
      await _requestNotificationPermission();
      
      // 2. Get and save FCM token
      await _setupFCMToken();
      
      // 3. Initialize Awesome Notifications
      await _initializeAwesomeNotifications();
      
      // 4. Setup FCM listeners
      _setupFCMListeners();
      
      // 5. SETUP CALLKIT LISTENERS
      await _setupCallKitListeners();
      
      // 6. Setup token refresh
      _setupTokenRefresh();
      
      // ⭐⭐⭐ 7. KIỂM TRA PENDING CALLS KHI KHỞI ĐỘNG
      await _checkPendingCallsOnStart();
      
      _isInitialized = true;
      print('✅ FCM Service initialized successfully');
      
    } catch (e) {
      print('❌ Error initializing FCM Service: $e');
    }
  }
  
  // ⭐⭐⭐ KIỂM TRA PENDING CALLS
  Future<void> _checkPendingCallsOnStart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pendingCallJson = prefs.getString('pending_call');
      
      if (pendingCallJson != null) {
        final pendingCall = jsonDecode(pendingCallJson);
        final data = pendingCall['data'] as Map<String, dynamic>;
        final timestamp = pendingCall['timestamp'] as int;
        
        // Kiểm tra nếu call còn mới (< 2 phút)
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - timestamp < 120000) {
          print('🎯 Found pending call from storage: ${data['call_id']}');
          await _processPendingCall(data);
        }
        
        // Xóa sau khi xử lý
        await prefs.remove('pending_call');
      }
    } catch (e) {
      print('❌ Error checking pending calls: $e');
    }
  }
  
  // ⭐⭐⭐ XỬ LÝ PENDING CALL
  Future<void> _processPendingCall(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      print('🔄 Processing pending call: $callId');
      
      // Đợi app khởi động xong
      await Future.delayed(Duration(seconds: 2));
      
      // Hiển thị CallKit UI
      await _showCallKitForPendingCall(data);
    } catch (e) {
      print('❌ Error processing pending call: $e');
    }
  }
  
  Future<void> _requestNotificationPermission() async {
    try {
      NotificationSettings settings = await _firebaseMessaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: true,
        provisional: false,
        sound: true,
      );
      
      print('📱 FCM Permission status: ${settings.authorizationStatus}');
      
      if (Platform.isIOS) {
        await _firebaseMessaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }
    } catch (e) {
      print('❌ Error requesting notification permission: $e');
    }
  }
  
  Future<void> _setupFCMToken() async {
    try {
      String? token = await _firebaseMessaging.getToken();
      if (token != null) {
        print('🔥 FCM Token: $token');
        await _saveFCMTokenToServer(token);
      }
    } catch (e) {
      print('❌ Error getting FCM token: $e');
    }
  }
  
  Future<void> _saveFCMTokenToServer(String token) async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        await _firestore
            .collection('user')
            .doc(user.uid)
            .update({
              'fcmToken': token,
              'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
            });
        print('✅ FCM Token saved to server');
      }
    } catch (e) {
      print('❌ Error saving FCM token to server: $e');
    }
  }
  
  Future<void> _initializeAwesomeNotifications() async {
    await AwesomeNotifications().initialize(
      null,
      [
        NotificationChannel(
          channelGroupKey: 'social_group',
          channelKey: 'friend_requests',
          channelName: 'Friend Requests',
          channelDescription: 'Notifications for friend requests',
          defaultColor: const Color(0xFF25D366),
          ledColor: Colors.white,
          importance: NotificationImportance.High,
          channelShowBadge: true,
          playSound: true,
          soundSource: 'resource://raw/res_notification_sound',
          enableVibration: true,
          locked: false,
        ),
        
        NotificationChannel(
          channelGroupKey: 'call_group',
          channelKey: 'incoming_calls',
          channelName: 'Cuộc gọi đến',
          channelDescription: 'Thông báo cho cuộc gọi đến với action buttons',
          defaultColor: Colors.green,
          ledColor: Colors.green,
          importance: NotificationImportance.Max,
          channelShowBadge: true,
          playSound: true,
          soundSource: 'resource://raw/ringtone',
          enableVibration: true,
          vibrationPattern: Int64List.fromList([1000, 500, 1000, 500, 1000]),
          enableLights: true,
          locked: true,
          defaultPrivacy: NotificationPrivacy.Public,
          onlyAlertOnce: false,
          criticalAlerts: true,
        ),
        
        NotificationChannel(
          channelGroupKey: 'basic_group',
          channelKey: 'basic_channel',
          channelName: 'Basic notifications',
          channelDescription: 'Basic notification channel',
          defaultColor: const Color(0xFF9D50DD),
          ledColor: Colors.white,
          importance: NotificationImportance.Max,
          channelShowBadge: true,
          playSound: true,
        ),
      ],
      channelGroups: [
        NotificationChannelGroup(
          channelGroupKey: 'social_group',
          channelGroupName: 'Social',
        ),
        NotificationChannelGroup(
          channelGroupKey: 'call_group',
          channelGroupName: 'Calls',
        ),
        NotificationChannelGroup(
          channelGroupKey: 'basic_group',
          channelGroupName: 'Basic',
        ),
      ],
      debug: true,
    );
    
    AwesomeNotifications().setListeners(
      onActionReceivedMethod: NotificationActionHandler.onActionReceived,
      onNotificationCreatedMethod: NotificationActionHandler.onNotificationCreated,
      onNotificationDisplayedMethod: NotificationActionHandler.onNotificationDisplayed,
      onDismissActionReceivedMethod: NotificationActionHandler.onNotificationDismissed,
    );
  }
  
  void _setupFCMListeners() {
    try {
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessageOpened);
      FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundMessage);
      
      print('✅ FCM listeners setup complete');
    } catch (e) {
      print('❌ Error setting up FCM listeners: $e');
    }
  }
  
  void _setupTokenRefresh() {
    _firebaseMessaging.onTokenRefresh.listen((token) {
      print('🔄 FCM Token refreshed: $token');
      _saveFCMTokenToServer(token);
    });
  }
  
  // ⭐⭐⭐ BACKGROUND MESSAGE HANDLER
  @pragma('vm:entry-point')
  static Future<void> _firebaseBackgroundMessage(RemoteMessage message) async {
    print('📱 Processing FCM message in background/quit state');
    
    WidgetsFlutterBinding.ensureInitialized();
    
    try {
      final data = message.data;
      final type = data['type'];
      
      print('📦 Background FCM type: $type');
      
      if (type == 'incoming_call') {
        print('📞 Incoming call in background state');
        
        // LƯU PENDING CALL
        await _savePendingCall(data);
        
        // KIỂM TRA APP STATE
        final appIsActive = await _isAppInForeground();
        
        if (appIsActive) {
          print('🔄 App is active, showing CallKit...');
          await _showCallKitFromBackground(data);
        } else {
          print('💤 App is not active, creating actionable notification...');
          await _createActionableCallNotification(data);
        }
      }
    } catch (e) {
      print('❌ Error in background message handler: $e');
    }
  }
  
  // ⭐⭐⭐ KIỂM TRA APP CÓ ĐANG CHẠY KHÔNG
  @pragma('vm:entry-point')
  static Future<bool> _isAppInForeground() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastResumeTime = prefs.getInt('last_app_resume') ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      return (now - lastResumeTime) < 10000; // 10 giây
    } catch (e) {
      return false;
    }
  }
  
  // ⭐⭐⭐ LƯU PENDING CALL
  @pragma('vm:entry-point')
  static Future<void> _savePendingCall(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pendingCall = {
        'data': data,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      await prefs.setString('pending_call', jsonEncode(pendingCall));
      print('💾 Saved pending call to storage');
    } catch (e) {
      print('❌ Error saving pending call: $e');
    }
  }
  
  // ⭐⭐⭐ HIỂN THỊ CALLKIT TỪ BACKGROUND
  @pragma('vm:entry-point')
  static Future<void> _showCallKitFromBackground(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      final callerName = data['caller_name']?.toString() ?? 'Người gọi';
      final callerId = data['caller_id']?.toString() ?? '';
      final callType = data['call_type']?.toString() ?? 'audio';
      final meetingId = data['meeting_id']?.toString() ?? '';
      
      print('📞 Showing CallKit from background: $callId');
      
      // TẠO PARAMS
      final params = CallKitParams(
        id: callId,
        nameCaller: callerName,
        appName: "What's Up",
        handle: callType == "video" ? 'Gọi video' : 'Gọi thoại',
        type: callType == "video" ? 1 : 0,
        duration: 45000, // 45 giây
        textAccept: 'Chấp nhận',
        textDecline: 'Từ chối',
        missedCallNotification: NotificationParams(
          callbackText: "Gọi lại",
          isShowCallback: true,
          subtitle: "Gọi ${callType == 'video' ? 'video' : 'thoại'} từ $callerName",
          showNotification: true
        ),
        extra: <String, dynamic>{
          'callId': callId,
          'callerId': callerId,
          'callerName': callerName,
          'callType': callType,
          'meetingId': meetingId,
          'fromBackground': 'true',
          'timestamp': DateTime.now().millisecondsSinceEpoch.toString(),
        },
        android: const AndroidParams(
          isCustomNotification: true,
          isShowLogo: true,
          isShowFullLockedScreen: true,
          ringtonePath: 'system_ringtone_default',
          backgroundColor: '#0955fa',
          actionColor: '#4CAF50',
          incomingCallNotificationChannelName: 'Cuộc gọi đến',
          missedCallNotificationChannelName: 'Cuộc gọi nhỡ',
        ),
        ios: const IOSParams(
          iconName: 'CallKitIcon',
          handleType: 'generic',
          supportsVideo: true,
          maximumCallGroups: 2,
          audioSessionActive: true,
        ),
      );
      
      // HIỂN THỊ CALLKIT
      await FlutterCallkitIncoming.showCallkitIncoming(params);
      print('✅ CallKit shown from background');
      
    } catch (e) {
      print('❌ Error showing CallKit from background: $e');
      // Fallback
      await _createActionableCallNotification(data);
    }
  }
  
  // ⭐⭐⭐ TẠO ACTIONABLE NOTIFICATION
  @pragma('vm:entry-point')
  static Future<void> _createActionableCallNotification(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      final callerName = data['caller_name']?.toString() ?? 'Người gọi';
      final callType = data['call_type']?.toString() ?? 'audio';
      final meetingId = data['meeting_id']?.toString() ?? '';
      
      print('📞 Creating actionable notification for: $callId');
      
      final Map<String, String> payload = {
        'type': 'incoming_call',
        'call_id': callId,
        'caller_name': callerName,
        'caller_id': data['caller_id']?.toString() ?? '',
        'call_type': callType,
        'meeting_id': meetingId,
        'notification_type': 'background_actionable',
        'timestamp': DateTime.now().millisecondsSinceEpoch.toString(),
      };
      
      await AwesomeNotifications().initialize(
        null,
        [
          NotificationChannel(
            channelKey: 'incoming_calls',
            channelName: 'Cuộc gọi đến',
            channelDescription: 'Thông báo cuộc gọi đến',
            defaultColor: Colors.green,
            ledColor: Colors.green,
            importance: NotificationImportance.Max,
            playSound: true,
            soundSource: 'resource://raw/ringtone',
            enableVibration: true,
          ),
        ],
        debug: true,
      );
      
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: _generateNotificationId(callId),
          channelKey: 'incoming_calls',
          title: '📞 Cuộc gọi đến',
          body: '$callerName đang gọi ${callType == "video" ? "video" : "thoại"}',
          payload: payload,
          notificationLayout: NotificationLayout.Default,
          wakeUpScreen: true,
          fullScreenIntent: true,
          category: NotificationCategory.Call,
          criticalAlert: true,
          color: Colors.green,
          displayOnForeground: true,
          displayOnBackground: true,
          locked: false,
        ),
        actionButtons: [
          NotificationActionButton(
            key: 'accept',
            label: '📞 Chấp nhận',
            color: Colors.green,
            actionType: ActionType.Default,
          ),
          NotificationActionButton(
            key: 'decline',
            label: '📵 Từ chối',
            color: Colors.red,
            actionType: ActionType.Default,
          ),
        ],
      );
      
      print('✅ Actionable notification created');
      
    } catch (e) {
      print('❌ Error creating actionable notification: $e');
    }
  }
  
  // ⭐⭐⭐ XỬ LÝ FOREGROUND MESSAGE
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    print('📱 Foreground FCM message received');
    print('📦 Data: ${message.data}');
    
    final data = message.data;
    final type = data['type'];
    
    switch (type) {
      case 'incoming_call':
        await _handleIncomingCallForeground(data);
        break;
      case 'friend_request':
        await showFriendRequestNotification(data);
        break;
      case 'friend_request_accepted':
        await _showFriendRequestAcceptedNotification(data);
        break;
      default:
        print('📨 Unknown FCM type: $type');
    }
  }
  
  // ⭐⭐⭐ XỬ LÝ INCOMING CALL FOREGROUND
  Future<void> _handleIncomingCallForeground(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      
      // KIỂM TRA ĐÃ CÓ NOTIFICATION CHO CALL NÀY CHƯA
      if (_isShowingCallNotification && _currentCallId == callId) {
        print('⚠️ Call notification already showing for: $callId');
        return;
      }
      
      _isShowingCallNotification = true;
      _currentCallId = callId;
      
      // HIỂN THỊ CALLKIT
      await showCallKitFromFCM(data);
      
    } catch (e) {
      print('❌ Error handling incoming call foreground: $e');
      // Fallback
      await _showCallNotificationWithActions(data);
    }
  }
  
  // ⭐⭐⭐ HIỂN THỊ CALLKIT TỪ FCM
  Future<void> showCallKitFromFCM(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      final callerName = data['caller_name']?.toString() ?? 'Người gọi';
      final callerId = data['caller_id']?.toString() ?? '';
      final callType = data['call_type']?.toString() ?? 'audio';
      final meetingId = data['meeting_id']?.toString() ?? '';
      
      print('📞 Showing CallKit from FCM: $callId');
      
      // KIỂM TRA ĐÃ CÓ CALL ACTIVE CHƯA
      final activeCalls = await FlutterCallkitIncoming.activeCalls();
      for (final call in activeCalls) {
        if (call['id'] == callId) {
          print('⚠️ Call already showing: $callId');
          return;
        }
      }
      
      final params = CallKitParams(
        id: callId,
        nameCaller: callerName,
        appName: "What's Up",
        handle: callType == "video" ? 'Gọi video' : 'Gọi thoại',
        type: callType == "video" ? 1 : 0,
        duration: 30000,
        textAccept: 'Chấp nhận',
        textDecline: 'Từ chối',
        extra: <String, dynamic>{
          'callId': callId,
          'callerId': callerId,
          'callerName': callerName,
          'callType': callType,
          'meetingId': meetingId,
          'fromFCM': 'true',
        },
        android: const AndroidParams(
          isCustomNotification: true,
          isShowLogo: true,
          ringtonePath: 'system_ringtone_default',
          backgroundColor: '#0955fa',
          actionColor: '#4CAF50',
        ),
        ios: const IOSParams(
          iconName: 'CallKitIcon',
          handleType: 'generic',
          supportsVideo: true,
          maximumCallGroups: 2,
        ),
      );
      
      await FlutterCallkitIncoming.showCallkitIncoming(params);
      print('✅ CallKit shown from FCM');
      
      // SETUP TIMER AUTO DISMISS
      _notificationTimer?.cancel();
      _notificationTimer = Timer(Duration(seconds: 30), () {
        _dismissCallNotification(callId);
      });
      
    } catch (e) {
      print('❌ Error showing CallKit from FCM: $e');
      throw e;
    }
  }
  
  // ⭐⭐⭐ HIỂN THỊ NOTIFICATION VỚI ACTIONS (FALLBACK)
  Future<void> _showCallNotificationWithActions(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      final callerName = data['caller_name']?.toString() ?? 'Người gọi';
      final callType = data['call_type']?.toString() ?? 'audio';
      final meetingId = data['meeting_id']?.toString() ?? '';
      
      final Map<String, String> payload = {
        'type': 'incoming_call',
        'call_id': callId,
        'caller_name': callerName,
        'caller_id': data['caller_id']?.toString() ?? '',
        'call_type': callType,
        'meeting_id': meetingId,
        'timestamp': DateTime.now().millisecondsSinceEpoch.toString(),
      };
      
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: _generateNotificationId(callId),
          channelKey: 'incoming_calls',
          title: '📞 Cuộc gọi đến',
          body: '$callerName đang gọi ${callType == "video" ? "video" : "thoại"}',
          payload: payload,
          notificationLayout: NotificationLayout.Default,
          wakeUpScreen: true,
          fullScreenIntent: true,
          category: NotificationCategory.Call,
          criticalAlert: true,
          color: Colors.green,
          displayOnForeground: true,
          locked: true,
        ),
        actionButtons: [
          NotificationActionButton(
            key: 'accept_$callId',
            label: '📞 Chấp nhận',
            color: Colors.green,
            actionType: ActionType.Default,
          ),
          NotificationActionButton(
            key: 'decline_$callId',
            label: '📵 Từ chối',
            color: Colors.red,
            actionType: ActionType.Default,
          ),
        ],
      );
      
    } catch (e) {
      print('❌ Error creating call notification: $e');
    }
  }
  
  Future<void> showFriendRequestNotification(Map<String, dynamic> data) async {
    try {
      final senderId = data['sender_id']?.toString() ?? '';
      final senderName = data['sender_name']?.toString() ?? 'Người dùng';
      final senderAvatar = data['sender_avatar']?.toString() ?? '';
      
      final Map<String, String> payload = {
        'type': 'friend_request',
        'sender_id': senderId,
        'sender_name': senderName,
        'sender_avatar': senderAvatar,
        'request_id': data['request_id']?.toString() ?? '',
      };
      
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
          channelKey: 'friend_requests',
          title: '📨 Lời mời kết bạn',
          body: '$senderName đã gửi lời mời kết bạn',
          payload: payload,
          notificationLayout: senderAvatar.isNotEmpty 
              ? NotificationLayout.BigPicture 
              : NotificationLayout.Default,
          bigPicture: senderAvatar,
          roundedBigPicture: true,
        ),
        actionButtons: [
          NotificationActionButton(
            key: 'accept',
            label: 'Chấp nhận',
            color: Colors.green,
            actionType: ActionType.Default,
          ),
          NotificationActionButton(
            key: 'reject', 
            label: 'Từ chối',
            color: Colors.red,
            actionType: ActionType.Default,
          ),
        ],
      );
      
    } catch (e) {
      print('❌ Error handling friend request: $e');
    }
  }
  
  Future<void> _showFriendRequestAcceptedNotification(Map<String, dynamic> data) async {
    try {
      final acceptorName = data['response_name']?.toString() ?? 'Người dùng';
      final acceptorAvatar = data['response_avatar']?.toString() ?? '';
      final typeResponse = data['type_response']?.toString() ?? 'chấp nhận';
      
      await AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
          channelKey: 'friend_requests',
          title: '✅ Phản hồi lời mời kết bạn',
          body: '$acceptorName đã $typeResponse lời mời kết bạn',
          notificationLayout: acceptorAvatar.isNotEmpty 
              ? NotificationLayout.BigPicture 
              : NotificationLayout.Default,
          bigPicture: acceptorAvatar,
          roundedBigPicture: true,
        ),
      );
      
    } catch (e) {
      print('❌ Error handling friend request accepted: $e');
    }
  }
  
  Future<void> _handleBackgroundMessageOpened(RemoteMessage message) async {
    print('📱 App opened from background notification');
    await _handleForegroundMessage(message);
  }
  
  // ⭐⭐⭐ SETUP CALLKIT LISTENERS
  Future<void> _setupCallKitListeners() async {
    try {
      print('🎧 Setting up CallKit listeners...');
      
      FlutterCallkitIncoming.onEvent.listen((event) async {
        print('📞 CallKit Event: ${event?.event}');
        
        final eventName = event?.event;
        final body = event?.body;
        final callId = body?['id']?.toString();
        final extra = body?['extra'] as Map<String, dynamic>?;
        
        switch (eventName) {
          case Event.actionCallIncoming:
            print('✅ Incoming call received via CallKit: $callId');
            break;
            
          case Event.actionCallAccept:
            print('✅ Call accepted via CallKit: $callId');
            await _handleCallKitAccept(callId, extra);
            break;
            
          case Event.actionCallDecline:
            print('❌ Call declined via CallKit: $callId');
            await _handleCallKitDecline(callId, extra);
            break;
            
          case Event.actionCallEnded:
            print('📞 Call ended: $callId');
            await _handleCallKitEnd(callId, extra);
            break;
            
          case Event.actionCallTimeout:
            print('⏰ Call timeout: $callId');
            await _handleCallKitTimeout(callId, extra);
            break;
            
          case Event.actionCallCallback:
            print('↩️ Call callback: $callId');
            await _handleCallKitCallback(callId, extra);
            break;
            
          default:
            print('Unknown CallKit event: $eventName');
            break;
        }
      });
      
      print('✅ CallKit listeners setup complete');
      
    } catch (e) {
      print('❌ Error setting up CallKit listeners: $e');
    }
  }
  
  Future<void> _handleCallKitAccept(String? callId, Map<String, dynamic>? extra) async {
    if (callId == null) return;
    
    try {
      print('🚀 Handling CallKit accept: $callId');
      
      // END CALLKIT UI
      await FlutterCallkitIncoming.endCall(callId);
      
      // ĐỢI VÀ KHỞI TẠO CONTROLLER
      await Future.delayed(Duration(milliseconds: 500));
      
      if (!Get.isRegistered<CallController>()) {
        Get.put(CallController(), permanent: true);
        await Future.delayed(Duration(milliseconds: 500));
      }
      
      final callController = Get.find<CallController>();
      
      // UPDATE CALL STATUS
      await callController.updateCallStatus(callId, 'accepted');
      
      // LẤY MEETING INFO
      final meetingId = extra?['meetingId']?.toString();
      final callerName = extra?['callerName']?.toString() ?? 'Người gọi';
      
      if (meetingId != null && meetingId.isNotEmpty) {
        print('🎯 Joining meeting: $meetingId');
        
        // ĐIỀU HƯỚNG ĐẾN MEETING PAGE
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (Get.currentRoute != '/MeetingPage') {
            Get.offAll(() => MeetingPage(
              meetingDetail: Meetingdetail(
                hostId: extra?['callerId']?.toString() ?? '',
                hostName: callerName,
                id: meetingId,
              ),
              meetingId: meetingId,
              name: callerName,
              isInitiator: false,
            ));
          }
        });
      }
      
      print('✅ CallKit accept handled successfully');
      
    } catch (e) {
      print('❌ Error handling CallKit accept: $e');
    }
  }
  
  Future<void> _handleCallKitDecline(String? callId, Map<String, dynamic>? extra) async {
    if (callId == null) return;
    
    try {
      print('🚫 Handling CallKit decline: $callId');
      
      await FlutterCallkitIncoming.endCall(callId);
      
      await Future.delayed(Duration(milliseconds: 500));
      
      if (!Get.isRegistered<CallController>()) {
        Get.put(CallController(), permanent: true);
      }
      
      final callController = Get.find<CallController>();
      await callController.updateCallStatus(callId, 'declined');
      
      print('✅ CallKit decline handled successfully');
      
    } catch (e) {
      print('❌ Error handling CallKit decline: $e');
    }
  }
  
  Future<void> _handleCallKitEnd(String? callId, Map<String, dynamic>? extra) async {
    if (callId == null) return;
    
    try {
      await FlutterCallkitIncoming.endCall(callId);
      
      if (Get.isRegistered<CallController>()) {
        final callController = Get.find<CallController>();
        await callController.updateCallStatus(callId, 'ended');
      }
    } catch (e) {
      print('❌ Error handling call end: $e');
    }
  }
  
  Future<void> _handleCallKitTimeout(String? callId, Map<String, dynamic>? extra) async {
    if (callId == null) return;
    
    try {
      await FlutterCallkitIncoming.endCall(callId);
      
      if (Get.isRegistered<CallController>()) {
        final callController = Get.find<CallController>();
        await callController.updateCallStatus(callId, 'missed');
      }
    } catch (e) {
      print('❌ Error handling call timeout: $e');
    }
  }
  
  Future<void> _handleCallKitCallback(String? callId, Map<String, dynamic>? extra) async {
    // Handle callback
    print('↩️ Call callback requested for: $callId');
  }
  
  // ⭐⭐⭐ HIỂN THỊ CALLKIT CHO PENDING CALL
  Future<void> _showCallKitForPendingCall(Map<String, dynamic> data) async {
    try {
      final callId = data['call_id']?.toString() ?? '';
      final callerName = data['caller_name']?.toString() ?? 'Người gọi';
      final callType = data['call_type']?.toString() ?? 'audio';
      
      print('📞 Showing CallKit for pending call: $callId');
      
      final params = CallKitParams(
        id: callId,
        nameCaller: callerName,
        appName: "What's Up",
        handle: 'Cuộc gọi từ quá khứ',
        type: callType == "video" ? 1 : 0,
        duration: 10000,
        textAccept: 'Mở',
        textDecline: 'Đóng',
        extra: <String, dynamic>{
          'callId': callId,
          'callerId': data['caller_id'],
          'callerName': callerName,
          'callType': callType,
          'meetingId': data['meeting_id'],
          'fromPending': 'true',
        },
      );
      
      await FlutterCallkitIncoming.showCallkitIncoming(params);
      print('✅ Pending CallKit shown');
      
    } catch (e) {
      print('❌ Error showing pending CallKit: $e');
    }
  }
  
  // ⭐⭐⭐ UPDATE APP STATE (Gọi từ main.dart)
  static void updateAppState(bool inForeground) async {
    _appInForeground = inForeground;
    
    if (inForeground) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('last_app_resume', DateTime.now().millisecondsSinceEpoch);
        
        // Resolve completer nếu app đang chờ
        if (_appInitializationCompleter != null && !_appInitializationCompleter!.isCompleted) {
          _appInitializationCompleter!.complete();
        }
      } catch (e) {
        print('❌ Error updating app state: $e');
      }
    }
  }
  
  // ⭐⭐⭐ DISMISS NOTIFICATION
  Future<void> _dismissCallNotification(String callId) async {
    try {
      await AwesomeNotifications().dismiss(_generateNotificationId(callId));
      _isShowingCallNotification = false;
      _currentCallId = null;
      _notificationTimer?.cancel();
    } catch (e) {
      print('❌ Error dismissing notification: $e');
    }
  }
  
  // ⭐⭐⭐ GENERATE NOTIFICATION ID
  static int _generateNotificationId(String callId) {
    try {
      if (callId.length >= 8) {
        return int.parse(callId.substring(0, 8), radix: 16).remainder(100000);
      }
    } catch (e) {
      print('⚠️ Error generating notification ID: $e');
    }
    return DateTime.now().millisecondsSinceEpoch.remainder(100000);
  }
  
  @override
  void onClose() {
    _notificationTimer?.cancel();
    _notificationSubscription?.cancel();
    super.onClose();
  }
}

// ⭐⭐⭐ NOTIFICATION ACTION HANDLER
class NotificationActionHandler {
  
  @pragma('vm:entry-point')
  static Future<void> onActionReceived(ReceivedAction receivedAction) async {
    print('🎯 Notification action received: ${receivedAction.id}');
    
    final payload = receivedAction.payload;
    final buttonKey = receivedAction.buttonKeyPressed;
    
    if (payload == null) return;
    
    final type = payload['type'];
    final notificationType = payload['notification_type'];
    
    // ⭐⭐⭐ XỬ LÝ BACKGROUND ACTIONABLE NOTIFICATION
    if (type == 'incoming_call' && notificationType == 'background_actionable') {
      final callId = payload['call_id'];
      
      // CẬP NHẬT APP STATE
      FCMService.updateAppState(true);
      
      if (buttonKey == 'accept') {
        print('✅ USER ACCEPTED BACKGROUND CALL: $callId');
        await _handleBackgroundCallAccept(payload);
      } 
      else if (buttonKey == 'decline') {
        print('❌ USER DECLINED BACKGROUND CALL: $callId');
        await _handleBackgroundCallDecline(payload);
      }
      else {
        print('🎯 USER TAPPED BACKGROUND CALL NOTIFICATION: $callId');
        await _handleBackgroundCallNotificationTap(payload);
      }
    }
    // XỬ LÝ FOREGROUND NOTIFICATION
    else if (type == 'incoming_call') {
      final callId = payload['call_id'];
      
      if (buttonKey != null && buttonKey.startsWith('accept_')) {
        print('✅ USER ACCEPTED CALL FROM NOTIFICATION: $callId');
        await _handleCallAcceptFromNotification(payload);
      } 
      else if (buttonKey != null && buttonKey.startsWith('decline_')) {
        print('❌ USER DECLINED CALL FROM NOTIFICATION: $callId');
        await _handleCallDeclineFromNotification(payload);
      }
      else {
        print('🎯 USER TAPPED CALL NOTIFICATION BODY: $callId');
        await _navigateToCallScreen(payload);
      }
    }
    else if (type == 'friend_request') {
      if (buttonKey == 'accept') {
        await _handleAcceptFriendRequest(payload);
      } else if (buttonKey == 'reject') {
        await _handleRejectFriendRequest(payload);
      }
    }
  }
  
  // ⭐⭐⭐ XỬ LÝ BACKGROUND CALL ACCEPT
  static Future<void> _handleBackgroundCallAccept(Map<String, dynamic> payload) async {
    try {
      final callId = payload['call_id'];
      final meetingId = payload['meeting_id'];
      final callerName = payload['caller_name'];
      
      print('🚀 Accepting background call: $callId');
      
      // XÓA NOTIFICATION
      await AwesomeNotifications().cancelAll();
      
      // ĐỢI APP KHỞI TẠO
      await Future.delayed(Duration(milliseconds: 1000));
      
      // KHỞI TẠO CALLKIT UI
      await _showCallKitForBackgroundAccept(callId, callerName, payload);
      
    } catch (e) {
      print('❌ Error accepting background call: $e');
    }
  }
  
  // ⭐⭐⭐ HIỂN THỊ CALLKIT SAU KHI ACCEPT TỪ BACKGROUND
  static Future<void> _showCallKitForBackgroundAccept(String callId, String callerName, Map<String, dynamic> payload) async {
    try {
      final callType = payload['call_type'] ?? 'audio';
      final meetingId = payload['meeting_id'] ?? '';
      
      final params = CallKitParams(
        id: callId,
        nameCaller: callerName,
        appName: "What's Up",
        handle: 'Cuộc gọi đang diễn ra',
        type: callType == "video" ? 1 : 0,
        duration: 0,
        extra: <String, dynamic>{
          'callId': callId,
          'callerId': payload['caller_id'],
          'callerName': callerName,
          'callType': callType,
          'meetingId': meetingId,
          'acceptedFromBackground': 'true',
        },
      );
      
      await FlutterCallkitIncoming.startCall(params);
      print('✅ CallKit started for accepted background call');
      
      // ĐIỀU HƯỚNG ĐẾN MEETING PAGE
      await _navigateToMeetingAfterAccept(payload);
      
    } catch (e) {
      print('❌ Error showing CallKit for accepted call: $e');
    }
  }
  
  // ⭐⭐⭐ XỬ LÝ BACKGROUND CALL DECLINE
  static Future<void> _handleBackgroundCallDecline(Map<String, dynamic> payload) async {
    try {
      final callId = payload['call_id'];
      
      await AwesomeNotifications().cancelAll();
      
      await Future.delayed(Duration(milliseconds: 1000));
      
      if (!Get.isRegistered<CallController>()) {
        Get.put(CallController(), permanent: true);
      }
      
      final callController = Get.find<CallController>();
      await callController.updateCallStatus(callId, 'declined');
      
      print('✅ Background call declined');
      
    } catch (e) {
      print('❌ Error declining background call: $e');
    }
  }
  
  // ⭐⭐⭐ XỬ LÝ TAP NOTIFICATION BODY
  static Future<void> _handleBackgroundCallNotificationTap(Map<String, dynamic> payload) async {
    final callId = payload['call_id'];
    print('🎯 Opening app for call: $callId');
    
    // APP SẼ TỰ ĐỘNG MỞ VÀ XỬ LÝ PENDING CALL
  }
  
  // ⭐⭐⭐ ĐIỀU HƯỚNG ĐẾN MEETING PAGE
  static Future<void> _navigateToMeetingAfterAccept(Map<String, dynamic> payload) async {
    try {
      final meetingId = payload['meeting_id'];
      final callerName = payload['caller_name'];
      final callerId = payload['caller_id'];
      
      if (meetingId != null && meetingId.isNotEmpty) {
        print('🎯 Navigating to meeting: $meetingId');
        
        await Future.delayed(Duration(seconds: 1));
        
        WidgetsBinding.instance.ensureSemantics();
        WidgetsBinding.instance.addPostFrameCallback((_) {
          Get.offAll(() => MeetingPage(
            meetingDetail: Meetingdetail(
              hostId: callerId,
              hostName: callerName,
              id: meetingId,
            ),
            meetingId: meetingId,
            name: callerName,
            isInitiator: false,
          ));
        });
      }
    } catch (e) {
      print('❌ Error navigating to meeting: $e');
    }
  }
  
  static Future<void> _handleCallAcceptFromNotification(Map<String, dynamic> payload) async {
    try {
      final callId = payload['call_id'];
      
      await AwesomeNotifications().cancelAll();
      
      await Future.delayed(Duration(milliseconds: 100));
      
      if (!Get.isRegistered<CallController>()) {
        Get.put(CallController(), permanent: true);
      }
      
      final callController = Get.find<CallController>();
      await callController.updateCallStatus(callId, 'accepted');
      
    } catch (e) {
      print('❌ Error accepting call from notification: $e');
    }
  }
  
  static Future<void> _handleCallDeclineFromNotification(Map<String, dynamic> payload) async {
    try {
      final callId = payload['call_id'];
      
      await AwesomeNotifications().cancelAll();
      
      await Future.delayed(Duration(milliseconds: 100));
      
      if (!Get.isRegistered<CallController>()) {
        Get.put(CallController(), permanent: true);
      }
      
      final callController = Get.find<CallController>();
      await callController.updateCallStatus(callId, 'declined');
      
    } catch (e) {
      print('❌ Error declining call from notification: $e');
    }
  }
  
  static Future<void> _navigateToCallScreen(Map<String, dynamic> payload) async {
    final meetingId = payload['meeting_id'];
    
    if (meetingId != null && meetingId.isNotEmpty) {
      Get.toNamed('/meeting', arguments: {
        'meetingId': meetingId,
        'isIncoming': true,
      });
    }
  }
  
  static Future<void> _handleAcceptFriendRequest(Map<String, dynamic> payload) async {
    try {
      final senderId = payload['sender_id'];
      
      await Future.delayed(Duration(milliseconds: 100));
      
      if (!Get.isRegistered<ContactController>()) {
        Get.put(ContactController(), permanent: true);
      }
      
      final contactController = Get.find<ContactController>();
      await contactController.acceptFriendRequest(senderId);
      
    } catch (e) {
      print('❌ Error accepting friend request: $e');
    }
  }
  
  static Future<void> _handleRejectFriendRequest(Map<String, dynamic> payload) async {
    try {
      final senderId = payload['sender_id'];
      
      await Future.delayed(Duration(milliseconds: 100));
      
      if (!Get.isRegistered<ContactController>()) {
        Get.put(ContactController(), permanent: true);
      }
      
      final contactController = Get.find<ContactController>();
      await contactController.rejectFriendRequest(senderId);
      
    } catch (e) {
      print('❌ Error rejecting friend request: $e');
    }
  }
  
  @pragma('vm:entry-point')
  static Future<void> onNotificationCreated(ReceivedNotification notification) async {
    print('📱 Notification created: ${notification.id}');
  }
  
  @pragma('vm:entry-point')
  static Future<void> onNotificationDisplayed(ReceivedNotification notification) async {
    print('📱 Notification displayed: ${notification.id}');
  }
  
  @pragma('vm:entry-point')
  static Future<void> onNotificationDismissed(ReceivedAction receivedAction) async {
    print('📱 Notification dismissed: ${receivedAction.id}');
  }
}