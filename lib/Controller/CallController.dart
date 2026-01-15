import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter/material.dart';
import 'package:flutter_callkit_incoming/entities/android_params.dart';
import 'package:flutter_callkit_incoming/entities/call_kit_params.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/entities/ios_params.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:uuid/uuid.dart';
import 'package:whats_up/Api/MeetingApi.dart';
import 'package:whats_up/Model/MeetingDetail.dart';
import 'package:whats_up/Model/NotificationModel.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Model/CallModel.dart';
import 'package:whats_up/Pages/Call/MeetingPage.dart';
import 'package:whats_up/Services/NotificationService.dart';

class CallController extends GetxController {
  final FirebaseAuth auth = FirebaseAuth.instance;
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final uuid = Uuid();
  StreamSubscription? _incomingCallSub;
  // ⭐⭐⭐ THÊM CÁC BIẾN QUAN TRỌNG
  static bool _isAcceptingCall = false;
  static String? _pendingMeetingId;
  static Meetingdetail? _pendingMeetingDetail;
  Timer? _navigationTimer;
  
  // ⭐⭐⭐ BIẾN ĐỂ KIỂM SOÁT INSTANCE DUY NHẤT
  static CallController? _instance;
  static bool get isInstanceActive => _instance != null;
  @override
  void onInit() {
    super.onInit();
    // ⭐⭐⭐ ĐẢM BẢO CHỈ 1 INSTANCE DUY NHẤT
    if (_instance != null && _instance != this) {
      print('⚠️ WARNING: Multiple CallController instances detected!');
      _instance?.onClose();
    }
    _instance = this;
    
    print('✅ CallController initialized - Instance: ${hashCode}');
    
    // ⭐⭐⭐ KHỞI TẠO SAU KHI APP ĐÃ SẴN SÀNG
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(Duration(seconds: 1));
      await initializeCallKit();
      await migrateOldCalls();
    });
  }
  Future<void> cancelCall(String callId, {String? reason}) async {
  try {
    final user = auth.currentUser;
    if (user == null) return;

    print('❌ User cancelling call: $callId');
    
    // ⭐⭐⭐ QUAN TRỌNG: END CALLKIT TRƯỚC KHI CẬP NHẬT FIRESTORE
    await FlutterCallkitIncoming.endCall(callId);
    
    // 1. Lấy thông tin call
    final callDoc = await db
        .collection('notification')
        .doc(user.uid)
        .collection('call')
        .doc(callId)
        .get();
    
    if (!callDoc.exists) {
      print('⚠️ Call document not found');
      return;
    }
    
    final data = callDoc.data() as Map<String, dynamic>;
    final receiverUid = data['receiverUid']?.toString();
    final callerUid = data['callerUid']?.toString();
    
    if (receiverUid == null || callerUid == null) {
      print('⚠️ Missing receiverUid or callerUid');
      return;
    }
    
    final isCaller = user.uid == callerUid;
    final isReceiver = user.uid == receiverUid;
    
    // 2. Cập nhật trạng thái theo từng trường hợp
    final batch = db.batch();
    
    if (isCaller) {
      // CASE 1: Caller hủy cuộc gọi (trước khi receiver nhấc máy)
      print('👤 Caller cancelling call before answer');
      
      // Caller -> cancelled
      batch.update(
        db.collection('notification').doc(callerUid).collection('call').doc(callId),
        {
          'status': 'cancelled',
          'endedAt': FieldValue.serverTimestamp(),
          'cancelledReason': reason ?? 'Caller cancelled',
        }
      );
      
      // Receiver -> missed
      batch.update(
        db.collection('notification').doc(receiverUid).collection('call').doc(callId),
        {
          'status': 'missed',
          'endedAt': FieldValue.serverTimestamp(),
          'cancelledBy': callerUid,
        }
      );
      
    } else if (isReceiver) {
      // CASE 2: Receiver từ chối cuộc gọi
      print('👤 Receiver declining call');
      
      // Receiver -> declined
      batch.update(
        db.collection('notification').doc(receiverUid).collection('call').doc(callId),
        {
          'status': 'declined',
          'endedAt': FieldValue.serverTimestamp(),
          'declinedReason': reason ?? 'Receiver declined',
        }
      );
      
      // Caller -> declined
      batch.update(
        db.collection('notification').doc(callerUid).collection('call').doc(callId),
        {
          'status': 'declined',
          'endedAt': FieldValue.serverTimestamp(),
          'declinedBy': receiverUid,
        }
      );
    }
    
    await batch.commit();
    
    print('✅ Call ${isCaller ? 'cancelled' : 'declined'} successfully');
    
  } catch (e) {
    print('❌ Error cancelling call: $e');
  }
}

  Future<void> initializeCallKit() async {
  try {
    await FlutterCallkitIncoming.requestNotificationPermission({
      "title": "Notification permission",
      "rationaleMessagePermission": "Notification permission is required to show incoming calls.",
      "postNotificationMessageRequired": "Please allow notification permission from settings."
    });

    await _requestFullScreenIntentPermission();
    
    // CLEANUP TOÀN DIỆN
    await _cleanupExistingCalls();
    await _cleanupStaleCalls();
    await _cleanupInvalidCalls(); // THÊM DÒNG NÀY
    await migrateOldCalls(); // THÊM DÒNG NÀY

    print('✅ CallKit initialized with full cleanup');

    if (auth.currentUser != null) {
      print('👂 Listening for incoming calls for user: ${auth.currentUser!.uid}');
      _incomingCallSub = getIncomingCalls().listen((snapshot) {
        print('📞 Incoming call snapshot: ${snapshot.docs.length} calls');
        
        if (snapshot.docs.isNotEmpty) {
          for (final doc in snapshot.docs) {
            final data = doc.data() as Map<String, dynamic>;
            print('🎯 Processing call: ${doc.id}');
            _processIncomingCall(data, doc.id);
          }
        }
      });
    }

    _setupCallKitListeners();
    
  } catch (e) {
    print('❌ Error initializing CallKit: $e');
  }
}
// PHƯƠNG THỨC KIỂM TRA KHI APP RESUMED
  Future<void> checkForActiveCallOnResume() async {
    try {
      print('🔄 Checking for active calls on app resume...');
      
      final activeCalls = await FlutterCallkitIncoming.activeCalls();
      if (activeCalls.isNotEmpty) {
        print('📞 Active call found: ${activeCalls.length}');
        
        // KIỂM TRA XEM CÓ PENDING MEETING KHÔNG
        if (_pendingMeetingId != null && _pendingMeetingDetail != null) {
          print('🎯 Found pending meeting, redirecting...');
          await _redirectToPendingMeeting();
        }
      }
    } catch (e) {
      print('❌ Error checking active calls on resume: $e');
    }
  }
  Future<void> _redirectToPendingMeeting() async {
    if (_pendingMeetingId == null || _pendingMeetingDetail == null) return;
    
    try {
      print('🚀 Redirecting to pending meeting: $_pendingMeetingId');
      
      // ĐẢM BẢO APP SẴN SÀNG
      await Future.delayed(Duration(milliseconds: 500));
      
      // KIỂM TRA ĐÃ Ở TRONG MEETING CHƯA
      if (Get.currentRoute == '/MeetingPage' || Get.currentRoute.contains('MeetingPage')) {
        print('⚠️ Already in meeting, skipping redirect');
        _clearPendingMeeting();
        return;
      }
      
      // ĐIỀU HƯỚNG
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Get.offAll(() => MeetingPage(
          meetingDetail: _pendingMeetingDetail!,
          meetingId: _pendingMeetingId!,
          name: _pendingMeetingDetail!.hostName!,
          isInitiator: false,
          onMeetingEnd: () async {
            await FlutterCallkitIncoming.endCall(_pendingMeetingId!);
            _cleanupInvalidCalls();
              _cleanupStaleCalls();
              _cleanupExistingCalls();
          },
        ));
        
        _clearPendingMeeting();
        print('✅ Redirected to meeting successfully');
      });
      
    } catch (e) {
      print('❌ Error redirecting to pending meeting: $e');
      _clearPendingMeeting();
    }
  }
  // ⭐⭐⭐ XÓA PENDING MEETING
  void _clearPendingMeeting() {
    _pendingMeetingId = null;
    _pendingMeetingDetail = null;
    _isAcceptingCall = false;
  }
  // THÊM PHƯƠNG THỨC MIGRATE CALL CŨ
Future<void> migrateOldCalls() async {
  try {
    final userUid = auth.currentUser?.uid;
    if (userUid == null) return;

    final oldCalls = await db
        .collection('notification')
        .doc(userUid)
        .collection('call')
        .where('meetingId', isNull: true)
        .where('status', whereIn: ['ringing', 'dialing'])
        .get();

    print('🔄 Migrating ${oldCalls.docs.length} old calls...');
    
    for (final doc in oldCalls.docs) {
      final data = doc.data();
      final callId = doc.id;
      
      // TẠO MEETING MỚI CHO CALL CŨ
      final meetingData = await startMeeting();
      if (meetingData != null) {
        final meetingId = meetingData['meetingId']!;
        
        // CẬP NHẬT CALL CŨ VỚI MEETINGID MỚI
        await db
            .collection('notification')
            .doc(userUid)
            .collection('call')
            .doc(callId)
            .update({'meetingId': meetingId});
            
        print('✅ Migrated call $callId with meetingId: $meetingId');
      }
    }
  } catch (e) {
    print('❌ Error migrating old calls: $e');
  }
}
  Future<void> _cleanupExistingCalls() async {
  try {
    final userUid = auth.currentUser?.uid;
    if (userUid == null) return;

    // XÓA CÁC CALL CŨ CÓ STATUS "dialing" HOẶC "ringing"
    final existingCalls = await db
        .collection("notification")
        .doc(userUid)
        .collection("call")
        .where("status", whereIn: ["ringing", "dialing"])
        .get();

    final batch = db.batch();
    for (final doc in existingCalls.docs) {
      batch.update(doc.reference, {'status': 'cancelled'});
      print('🧹 Cleaned up existing call: ${doc.id}');
    }
    
    await batch.commit();
  } catch (e) {
    print('❌ Error cleaning up existing calls: $e');
  }
}
// CLEANUP TRIỆT ĐỂ
Future<void> _cleanupInvalidCalls() async {
  try {
    final userUid = auth.currentUser?.uid;
    if (userUid == null) return;

    // TÌM CÁC CALL KHÔNG CÓ MEETINGID VÀ ĐÃ CŨ
    final invalidCalls = await db
        .collection('notification')
        .doc(userUid)
        .collection('call')
        .where('meetingId', isNull: true)
        .get();

    final batch = db.batch();
    int deletedCount = 0;
    
    for (final doc in invalidCalls.docs) {
      final data = doc.data();
      final createdAt = data['createdAt'] as Timestamp?;
      
      // XÓA CALL CŨ HƠN 1 PHÚT HOẶC KHÔNG CÓ createdAT
      if (createdAt == null || 
          DateTime.now().difference(createdAt.toDate()).inMinutes > 1) {
        batch.delete(doc.reference);
        deletedCount++;
        print('🧹 Deleted invalid call: ${doc.id}');
      }
    }
    
    await batch.commit();
    print('✅ Cleaned up $deletedCount invalid calls');
    
  } catch (e) {
    print('❌ Error cleaning up invalid calls: $e');
  }
}
  

  void _setupCallKitListeners() {
    FlutterCallkitIncoming.onEvent.listen((event) async {
      final eventName = event?.event;
      final callId = event?.body?['id']?.toString();
      final receiverId = event?.body?['extra']?['receiverId']?.toString();
      final callerName = event?.body?['nameCaller']?.toString();
      final type = event?.body?['type']?.toString();

      print("📞 CALL EVENT: $eventName");
      print("🎯 Call ID: $callId");
      print("👤 Receiver ID: $receiverId");

      switch (eventName) {
        case Event.actionCallIncoming:
          print('✅ Incoming call received');
          break;

        case Event.actionCallAccept:
          await _handleCallAccept(callId, receiverId, type);
          break;

        case Event.actionCallDecline:
          await _handleCallDecline(callId);
          break;

        case Event.actionCallEnded:
          await _handleCallEnd(callId);
          break;

        case Event.actionCallTimeout:
          await _handleCallTimeout(callId, callerName);
          break;

        default:
          print('🔔 Unhandled event: $eventName');
      }
    });
  }

 Future<void> _handleCallAccept(String? callId, String? receiverId, String? type) async {
    if (callId == null || receiverId == null) {
      print('❌ Missing callId or receiverId');
      return;
    }

    // ⭐⭐⭐ NGĂN CHẶN MULTIPLE ACCEPT
    if (_isAcceptingCall) {
      print('⚠️ Call acceptance already in progress');
      return;
    }
    
    _isAcceptingCall = true;

    try {
      print('✅ User accepted call: $callId');
      
      // END CALLKIT NGAY LẬP TỨC
      await FlutterCallkitIncoming.endCall(callId);
      
      final user = auth.currentUser;
    if (user != null) {
      print('🔄 Updating call status to "accepted"...');
      
      // Update cho receiver (người nhận)
      await updateCallStatus(callId, 'accepted');
      
      // Tìm caller ID từ call document
      final callDoc = await db
          .collection('notification')
          .doc(user.uid)
          .collection('call')
          .doc(callId)
          .get();
      
      if (callDoc.exists) {
        final data = callDoc.data() as Map<String, dynamic>;
        final callerUid = data['callerUid']?.toString();
        final receiverUid = data['receiverUid']?.toString();
        
        if (callerUid != null && receiverUid != null) {
          final batch = db.batch();
          
          // 2. Cập nhật cho receiver (người nhận) -> "accepted"
          batch.update(
            db.collection('notification').doc(receiverUid).collection('call').doc(callId),
            {'status': 'accepted'}
          );
          
          // 3. Cập nhật cho caller (người gọi) -> "dialing"
          batch.update(
            db.collection('notification').doc(callerUid).collection('call').doc(callId),
            {'status': 'dialing'}
          );
          
          await batch.commit();
          print('✅ Updated call status: receiver=accepted, caller=dialing');
        }
      }
    }
      
      // LẤY MEETING ID
      String? meetingId = await getMeetingIdFromCall(callId);
      if (meetingId == null) {
        meetingId = callId;
        print('⚠️ Using callId as meetingId: $meetingId');
      }
      
      print('🎯 Joining meeting: $meetingId');
      
      // KIỂM TRA ĐÃ Ở TRONG MEETING CHƯA
      if (Get.currentRoute == '/MeetingPage' || Get.currentRoute.contains('MeetingPage')) {
        print('⚠️ Already in meeting, no navigation needed');
        _isAcceptingCall = false;
        return;
      }
      
      // JOIN MEETING
      final meetingData = await joinMeeting(meetingId);
      if (meetingData == null) {
        print('❌ Failed to join meeting');
        _isAcceptingCall = false;
        return;
      }

      // TẠO MEETING DETAIL
      final meetingDetail = Meetingdetail(
        hostId: meetingData['hostId'] ?? '',
        hostName: meetingData['hostName'] ?? 'Host',
        id: meetingId,
      );
      
      // ⭐⭐⭐ LƯU THÔNG TIN MEETING ĐỂ REDIRECT SAU
      _pendingMeetingId = meetingId;
      _pendingMeetingDetail = meetingDetail;
      
      // ⭐⭐⭐ THỬ NAVIGATE NGAY NẾU APP ĐANG ACTIVE
      if (Get.isSnackbarOpen == false && Get.isDialogOpen == false) {
        await _navigateToMeetingDirectly(meetingDetail, meetingId);
      } else {
        // NẾU KHÔNG THỂ NAVIGATE NGAY, LƯU LẠI ĐỂ REDIRECT KHI APP RESUMED
        print('⏳ App not ready for navigation, saving meeting for later redirect');
      }
      
    } catch (e) {
      print('❌ Error accepting call: $e');
      await FlutterCallkitIncoming.endCall(callId);
    } finally {
      // ⭐⭐⭐ RESET SAU 3 GIÂY ĐỂ TRÁNH BLOCK
      Timer(Duration(seconds: 3), () {
        _isAcceptingCall = false;
      });
    }
  }
  Future<void> endCallForBoth(String callId) async {
  try {
    final user = auth.currentUser;
    if (user == null) return;

    print('🔚 Ending call for both parties: $callId');
    
    // 1. Lấy thông tin call
    final callDoc = await db
        .collection('notification')
        .doc(user.uid)
        .collection('call')
        .doc(callId)
        .get();
    
    if (!callDoc.exists) {
      print('⚠️ Call document not found');
      return;
    }
    
    final data = callDoc.data() as Map<String, dynamic>;
    final receiverUid = data['receiverUid']?.toString();
    final callerUid = data['callerUid']?.toString();
    final currentStatus = data['status']?.toString() ?? '';
    final isCaller = user.uid == callerUid;
    
    if (receiverUid == null || callerUid == null) {
      print('⚠️ Missing receiverUid or callerUid');
      return;
    }
    
    // 2. Xác định status cuối cùng
    String callerFinalStatus = 'ended';
    String receiverFinalStatus = 'ended';
    
    // ⭐⭐⭐ QUAN TRỌNG: Nếu caller kết thúc cuộc gọi SAU KHI ĐÃ NÓI CHUYỆN
    // thì cả 2 đều là 'ended'
    // Nhưng nếu caller hủy TRƯỚC KHI receiver nhấc máy
    // thì phải gọi cancelCall() thay vì endCallForBoth()
    
    // Kiểm tra nếu đang trong trạng thái dialing/accepted -> ended
    // Nếu đã bị missed/cancelled trước đó -> giữ nguyên
    if (currentStatus == 'missed' || currentStatus == 'cancelled' || 
        currentStatus == 'declined' || currentStatus == 'timeout') {
      callerFinalStatus = currentStatus;
      receiverFinalStatus = currentStatus;
      print('⚠️ Call already $currentStatus, keeping status');
    }
    
    // 3. Cập nhật cho cả 2 bên
    final batch = db.batch();
    
    // Cho caller
    batch.update(
      db.collection('notification').doc(callerUid).collection('call').doc(callId),
      {
        'status': callerFinalStatus,
        'endedAt': FieldValue.serverTimestamp(),
      }
    );
    
    // Cho receiver
    batch.update(
      db.collection('notification').doc(receiverUid).collection('call').doc(callId),
      {
        'status': receiverFinalStatus,
        'endedAt': FieldValue.serverTimestamp(),
      }
    );
    
    await batch.commit();
    
    // 4. End CallKit UI
    await FlutterCallkitIncoming.endCall(callId);
    
    print('✅ Call ended: caller=$callerFinalStatus, receiver=$receiverFinalStatus');
    
  } catch (e) {
    print('❌ Error ending call for both: $e');
  }
}
  Future<void> _navigateToMeetingDirectly(Meetingdetail meetingDetail, String meetingId) async {
    try {
      // ĐẢM BẢO APP ĐÃ SẴN SÀNG
      await Future.delayed(Duration(milliseconds: 300));
      
      // HỦY TIMER CŨ NẾU CÓ
      _navigationTimer?.cancel();
      
      // DÙNG TIMER ĐỂ ĐẢM BẢO NAVIGATION CHỈ XẢY RA 1 LẦN
      _navigationTimer = Timer(Duration(milliseconds: 500), () {
        if (Get.currentRoute == '/MeetingPage' || Get.currentRoute.contains('MeetingPage')) {
          print('⚠️ Already in MeetingPage, skipping navigation');
          _clearPendingMeeting();
          return;
        }
        
        print('🚀 Navigating to MeetingPage directly...');
        
        Get.to(
          () => MeetingPage(
            meetingDetail: meetingDetail,
            meetingId: meetingId,
            name: meetingDetail.hostName!,
            isInitiator: false,
            onMeetingEnd: () async {
              await FlutterCallkitIncoming.endCall(meetingId);
              _cleanupInvalidCalls();
              _cleanupStaleCalls();
              _cleanupExistingCalls();
            },
          ),
          transition: Transition.noTransition,
          duration: Duration.zero,
        );
        
        _clearPendingMeeting();
        print('✅ Navigation completed');
      });
      
    } catch (e) {
      print('❌ Error in direct navigation: $e');
      _clearPendingMeeting();
    }
  }

  Future<void> _handleCallDecline(String? callId) async {
    if (callId == null) return;
    
    try {
      print('❌ User declined call: $callId');
      await updateCallStatus(callId, 'declined');
      // await deleteCall(callId);
      await FlutterCallkitIncoming.endCall(callId);
    } catch (e) {
      print('❌ Error declining call: $e');
    }
  }

  Future<void> _handleCallEnd(String? callId) async {
    if (callId == null) return;
    
    try {
      await updateCallStatus(callId, 'ended');
      // await deleteCall(callId);
      print('✅ Call ended successfully');
    } catch (e) {
      print('❌ Error ending call: $e');
    }
  }

  Future<void> _handleCallTimeout(String? callId, String? callerName) async {
  if (callId == null) return;
  
  try {
    print('⏰ Call timeout for: $callId');
    
    final user = auth.currentUser;
    if (user == null) return;
    
    // Lấy thông tin call
    final callDoc = await db
        .collection('notification')
        .doc(user.uid)
        .collection('call')
        .doc(callId)
        .get();
    
    if (!callDoc.exists) return;
    
    final data = callDoc.data() as Map<String, dynamic>;
    final receiverUid = data['receiverUid']?.toString();
    final callerUid = data['callerUid']?.toString();
    
    if (receiverUid == null || callerUid == null) return;
    
    // Xác định người dùng hiện tại là caller hay receiver
    final isReceiver = user.uid == receiverUid;
    
    final batch = db.batch();
    
    if (isReceiver) {
      // CASE 3: Receiver không bắt máy (timeout)
      print('⏰ Receiver missed call (timeout)');
      
      // Receiver -> missed
      batch.update(
        db.collection('notification').doc(receiverUid).collection('call').doc(callId),
        {
          'status': 'missed',
          'endedAt': FieldValue.serverTimestamp(),
          'timeout': true,
        }
      );
      
      // Caller -> missed (vì receiver không bắt máy)
      batch.update(
        db.collection('notification').doc(callerUid).collection('call').doc(callId),
        {
          'status': 'missed',
          'endedAt': FieldValue.serverTimestamp(),
          'timeout': true,
        }
      );
    } else {
      // Caller thấy timeout (receiver không bắt máy)
      print('⏰ Caller side timeout');
      
      // Giữ nguyên status cancelled nếu đã hủy
      final currentStatus = data['status']?.toString() ?? '';
      if (currentStatus != 'cancelled') {
        batch.update(
          db.collection('notification').doc(callerUid).collection('call').doc(callId),
          {
            'status': 'timeout',
            'endedAt': FieldValue.serverTimestamp(),
          }
        );
      }
    }
    
    await batch.commit();
    
    // Hiển thị notification cho missed call
    if (isReceiver && callerName != null) {
      await showMissedCallNotification(callerName);
    }
    
    print('✅ Call timeout handled');
    
  } catch (e) {
    print('❌ Error handling call timeout: $e');
  }
}

  Future<void> _requestFullScreenIntentPermission() async {
    bool canUse = await FlutterCallkitIncoming.canUseFullScreenIntent();
    if (!canUse) {
      await FlutterCallkitIncoming.requestFullIntentPermission();
    }
  }

Future<String>  callAction(User receiver, User caller, String type) async {
  try {
    // KIỂM TRA CALL EXISTING TRƯỚC
    final existingReceiverCalls = await db
        .collection('notification')
        .doc(receiver.id)
        .collection('call')
        .where('status', whereIn: ['ringing', 'dialing'])
        .limit(1)
        .get();

    if (existingReceiverCalls.docs.isNotEmpty) {
      print('❌ Receiver is already in a call: ${existingReceiverCalls.docs.first.id}');
      
      final existingCall = existingReceiverCalls.docs.first.data();
      final existingCallerId = existingCall['callerUid']?.toString();
      
      if (existingCallerId == receiver.id) {
        print('🔄 Call conflict detected - both users calling each other');
        
        final conflictMeetingId = existingCall['meetingId']?.toString();
        final conflictCallId = existingReceiverCalls.docs.first.id;
        
        print('🔍 Conflict meetingId from existing call: $conflictMeetingId');
        
        if (conflictMeetingId != null && conflictMeetingId.isNotEmpty) {
          return "conflict:$conflictMeetingId";
        } else {
          print('🔄 No meetingId in old call, creating new meeting...');
          final newMeetingData = await startMeeting();
          if (newMeetingData != null) {
            final newMeetingId = newMeetingData['meetingId']!;
            
            // ⭐⭐⭐ CẬP NHẬT CALL CŨ VỚI MEETINGID MỚI
            await db
                .collection('notification')
                .doc(receiver.id)
                .collection('call')
                .doc(conflictCallId)
                .update({'meetingId': newMeetingId});
                
            // ⭐⭐⭐ QUAN TRỌNG: CẬP NHẬT CẢ CHO CALLER
            await db
                .collection('notification')
                .doc(caller.id)
                .collection('call')
                .doc(conflictCallId)
                .set({
                  'meetingId': newMeetingId,
                  'status': 'ringing',
                  'receiverUid': receiver.id,
                  'callerUid': caller.id,
                  'createdAt': FieldValue.serverTimestamp(),
                }, SetOptions(merge: true));
            
            print('✅ Updated old call with new meetingId: $newMeetingId');
            return "conflict:$newMeetingId";
          } else {
            print('❌ Failed to create meeting for conflict');
            return "error";
          }
        }
      }
      
      return "busy";
    }

    // TẠO MEETING MỚI NẾU KHÔNG CÓ CONFLICT
    final meetingData = await startMeeting();
    if (meetingData == null) {
      print('❌ Failed to create meeting');
      return "error";
    }

    String meetingId = meetingData['meetingId']!;
    String callId = meetingId; // Sử dụng meetingId làm callId
    
    print('✅ Meeting created: $meetingId');

    // KIỂM TRA NGƯỜI GỌI
    final existingCallerCalls = await db
        .collection('notification')
        .doc(caller.id)
        .collection('call')
        .where('status', whereIn: ['ringing', 'dialing', 'accepted'])
        .get();

    if (existingCallerCalls.docs.isNotEmpty) {
      print('❌ Caller is already in a call');
      return "busy";
    }

    // TẠO CALL MỚI
    var newCall = CallModel(
      id: callId,
      callerEmail: caller.email,
      callerPic: caller.profileImage,
      callerUid: caller.id,
      receiverEmail: receiver.email,
      receiverName: receiver.name,
      receiverPic: receiver.profileImage,
      receiverUid: receiver.id,
      callerName: caller.name,
      status: "ringing",
      type: type,
      meetingId: meetingId,
    );

    // TÌM CHỖ NÀY trong callAction
    final receiverRef = db
        .collection('notification')
        .doc(receiver.id)
        .collection('call')
        .doc(callId);

    final callerRef = db
        .collection('notification')
        .doc(caller.id)
        .collection('call')
        .doc(callId);

    final callData = {
      ...newCall.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
      'meetingId': meetingId,
    };

    // ⭐⭐⭐ SỬA ĐOẠN NÀY:
    print('📝 Creating call documents...');
    print('   - Receiver: ${receiver.id}');
    print('   - Caller: ${caller.id}');
    print('   - Call ID: $callId');

    // TẠO BATCH ĐỂ THỰC HIỆN CÙNG LÚC
    final batch = db.batch();

    // 1. Tạo cho receiver
    batch.set(receiverRef, callData);
    print('✅ Added receiver to batch');

    // 2. Tạo cho caller  
    batch.set(callerRef, callData);
    print('✅ Added caller to batch');

    // 3. COMMIT BATCH
    try {
      await batch.commit();
      print('✅ Batch committed successfully - both documents created');
    } catch (e) {
      print('❌ Batch commit failed: $e');
      return "error";
    }
    
    // ⭐⭐⭐ DEBUG: KIỂM TRA XEM DOCUMENT ĐÃ TẠO CHƯA
    final checkReceiver = await receiverRef.get();
    final checkCaller = await callerRef.get();
    print('🔍 Debug - Receiver doc exists: ${checkReceiver.exists}');
    print('🔍 Debug - Caller doc exists: ${checkCaller.exists}');
    
    if (checkReceiver.exists && checkCaller.exists) {
      print('🎯 Both call documents created successfully');
      
      // ⭐⭐⭐ THÊM DELAY TRƯỚC KHI GỬI PUSH NOTIFICATION
      // Để đảm bảo caller có thời gian hủy trước khi receiver nhận thông báo
      await Future.delayed(Duration(milliseconds: 500));
      
      // KIỂM TRA LẠI STATUS TRƯỚC KHI GỬI PUSH
      final currentCallDoc = await db
          .collection('notification')
          .doc(caller.id)
          .collection('call')
          .doc(callId)
          .get();
      
      if (currentCallDoc.exists) {
        final currentData = currentCallDoc.data() as Map<String, dynamic>;
        final currentStatus = currentData['status']?.toString() ?? '';
        
        if (currentStatus == 'ringing') {
          // Chỉ gửi push notification nếu vẫn còn ringing
          await sendCallPushNotification(receiver, caller, callId, type, meetingId);
        } else {
          print('⚠️ Call status changed to $currentStatus, skipping push notification');
        }
      }
      final notification = AppNotification(
        id: callId,
        type: 'incoming_call',
        title: 'Cuộc gọi ${type == 'video' ? 'video' : 'thoại'}',
        body: '${caller.name} đang gọi bạn',
        senderId: caller.id,
        senderName: caller.name,
        senderAvatar: caller.profileImage,
        receiverId: receiver.id,
        callId: callId,
        meetingId: meetingId,
        timestamp: DateTime.now(),
      );
      
      // Send push notification
      await NotificationService().sendNotification(
        targetUserId: receiver.id!,
        notification: notification,
      );
      return callId;
    } else {
      print('❌ Failed to create call documents');
      return "error";
    }
    
  } catch (e, stack) {
    print("❌ Error creating call: $e");
    print("Stack trace: $stack");
    return "error";
  }
}

  // LẤY MEETING ID TỪ CALL
  Future<String?> getMeetingIdFromCall(String callId) async {
    try {
      final userUid = auth.currentUser?.uid;
      if (userUid == null) return null;

      final callDoc = await db
          .collection('notification')
          .doc(userUid)
          .collection('call')
          .doc(callId)
          .get();

      if (callDoc.exists) {
        final data = callDoc.data() as Map<String, dynamic>;
        return data['meetingId']?.toString();
      }
      return null;
    } catch (e) {
      print('❌ Error getting meeting ID: $e');
      return null;
    }
  }

  Stream<QuerySnapshot> getIncomingCalls() {
  final user = auth.currentUser;
  if (user == null) return const Stream.empty();

  return db
      .collection("notification")
      .doc(user.uid)
      .collection("call")
      .where("receiverUid", isEqualTo: user.uid)
      .where("status", isEqualTo: "ringing") // 🚨 CHỈ LẤY CÁC CALL CÓ STATUS "ringing"
      .snapshots();
}

  void _processIncomingCall(Map<String, dynamic> data, String callId) async {
  final status = data['status']?.toString() ?? '';
  final callerName = data['callerName']?.toString() ?? "Người gọi";
  final callerPic = data['callerPic']?.toString() ?? '';
  final receiverId = data['receiverUid']?.toString() ?? '';
  final type = data['type']?.toString() ?? 'audio';
  final meetingId = data['meetingId']?.toString() ?? callId;
  final currentUserUid = auth.currentUser?.uid ?? '';
  
  print('📞 Processing call: $callId');
  print('   Status: $status');
  print('   Receiver ID: $receiverId');
  print('   Current User: $currentUserUid');
  
  // 🔴 QUAN TRỌNG: KIỂM TRA NGAY NẾU CALL ĐÃ HỦY/ENDED
  // DANH SÁCH CÁC STATUS KHÔNG HIỂN THỊ CALLKIT
  final invalidStatuses = [
    'cancelled', 'cancelled_by_caller', 'ended', 
    'declined', 'missed', 'timeout'
  ];
  
  if (invalidStatuses.contains(status)) {
    print('⚠️ Call already $status, CLEANING UP IMMEDIATELY!');
    
    // Cleanup ngay lập tức - KHÔNG HIỂN THỊ GÌ CẢ
    Future.microtask(() async {
      try {
        await FlutterCallkitIncoming.endCall(callId);
        print('✅ Cleaned up $status call');
      } catch (e) {
        print('⚠️ Cleanup error: $e');
      }
    });
    
    return;
  }
  
  // KIỂM TRA NGƯỜI NHẬN CÓ PHẢI LÀ USER HIỆN TẠI KHÔNG
  if (receiverId != currentUserUid) {
    print('❌ SKIP: Receiver ID mismatch - $receiverId != $currentUserUid');
    
    // ⭐⭐⭐ THÊM: KIỂM TRA XEM USER CÓ PHẢI LÀ CALLER KHÔNG
    final callerUid = data['callerUid']?.toString();
    if (callerUid == currentUserUid) {
      print('ℹ️ User is caller, checking call status...');
      
      // Nếu caller đang trong trạng thái ringing nhưng đã hủy
      if (status == 'ringing' || status == 'dialing') {
        print('⚠️ Caller found ringing call - double-checking cancellation');
        
        // Kiểm tra lại status từ Firestore
        try {
          final latestDoc = await db
              .collection('notification')
              .doc(currentUserUid)
              .collection('call')
              .doc(callId)
              .get();
          
          if (latestDoc.exists) {
            final latestData = latestDoc.data() as Map<String, dynamic>;
            final latestStatus = latestData['status']?.toString();
            
            if (invalidStatuses.contains(latestStatus)) {
              print('🔄 Call was cancelled after creation, ending CallKit');
              await FlutterCallkitIncoming.endCall(callId);
              return;
            }
          }
        } catch (e) {
          print('⚠️ Error double-checking status: $e');
        }
      }
    }
    return;
  }
  
  // KIỂM TRA CALL CÓ QUÁ CŨ KHÔNG
  final createdAt = data['createdAt'] as Timestamp?;
  if (createdAt != null) {
    final now = DateTime.now();
    final callAge = now.difference(createdAt.toDate()).inSeconds;
    
    if (callAge > 45) { // Call quá 45 giây
      print('⏰ Call is too old ($callAge seconds), auto-cancelling...');
      
      // Tự động hủy call cũ
      await updateCallStatus(callId, 'missed');
      await FlutterCallkitIncoming.endCall(callId);
      
      return;
    }
  }
  
  // ⭐⭐⭐ QUAN TRỌNG: DOUBLE CHECK STATUS TRƯỚC KHI HIỂN THỊ
  // Lấy lại document từ Firestore để có status mới nhất
  try {
    final freshDoc = await db
        .collection('notification')
        .doc(currentUserUid)
        .collection('call')
        .doc(callId)
        .get();
    
    if (freshDoc.exists) {
      final freshData = freshDoc.data() as Map<String, dynamic>;
      final freshStatus = freshData['status']?.toString() ?? '';
      
      print('🔄 Fresh status check: $freshStatus');
      
      if (invalidStatuses.contains(freshStatus)) {
        print('❌ Call already $freshStatus, NOT showing CallKit');
        await FlutterCallkitIncoming.endCall(callId);
        return;
      }
    }
  } catch (e) {
    print('⚠️ Error checking fresh status: $e');
    // Tiếp tục xử lý nếu có lỗi
  }
  
  // CHỈ HIỂN THỊ KHI STATUS LÀ ringing
  if (status == 'ringing') {
    print('🎯 Showing incoming call UI for: $callId');
    showIncomingCall(callId, callerName, callerPic, receiverId, type, meetingId);
  } else {
    print('⏸️  Call status not acceptable for CallKit: $status');
    // End CallKit nếu không phải ringing
    await FlutterCallkitIncoming.endCall(callId);
  }
}

  Future<void> _cleanupStaleCalls() async {
    try {
      final userUid = auth.currentUser?.uid;
      if (userUid == null) return;

      final now = DateTime.now();
      final fiveMinutesAgo = now.subtract(Duration(minutes: 5));

      final staleCalls = await db
          .collection("notification")
          .doc(userUid)
          .collection("call")
          .where("status", whereIn: ["ringing", "dialing"])
          .get();

      final batch = db.batch();
      for (final doc in staleCalls.docs) {
        final data = doc.data();
        final createdAt = data['createdAt'] as Timestamp?;
        
        if (createdAt == null || createdAt.toDate().isBefore(fiveMinutesAgo)) {
          batch.update(doc.reference, {'status': 'timeout'});
          print('🧹 Cleaned up stale call: ${doc.id}');
        }
      }
      
      await batch.commit();
    } catch (e) {
      print('❌ Error cleaning up stale calls: $e');
    }
  }

  Future<void> updateCallStatus(String? callId, String status) async {
  if (callId == null || auth.currentUser == null) return;
  
  try {
    print('🔄 Updating call status: $callId -> $status');
    
    // End CallKit nếu là trạng thái kết thúc
    if (status == 'cancelled' || status == 'missed' || 
        status == 'ended' || status == 'declined' || status == 'timeout') {
      await FlutterCallkitIncoming.endCall(callId);
    }
    
    // 1. Lấy thông tin call
    final callDoc = await db
        .collection("notification")
        .doc(auth.currentUser!.uid)
        .collection("call")
        .doc(callId)
        .get();
    
    if (!callDoc.exists) {
      print('❌ Call document not found');
      return;
    }
    
    final data = callDoc.data() as Map<String, dynamic>;
    final receiverUid = data['receiverUid']?.toString();
    final callerUid = data['callerUid']?.toString();
    final currentStatus = data['status']?.toString() ?? '';
    
    if (callerUid == null || receiverUid == null) {
      print('❌ Missing callerUid or receiverUid');
      return;
    }
    
    // 2. Logic xử lý status đặc biệt
    String callerNewStatus = status;
    String receiverNewStatus = status;
    
    // CASE: Receiver accepted -> caller dialing
    if (status == 'accepted' && auth.currentUser!.uid == receiverUid) {
      callerNewStatus = 'dialing';
      receiverNewStatus = 'accepted';
    }
    
    // CASE: Caller cancelled -> receiver missed
    if (status == 'cancelled' && auth.currentUser!.uid == callerUid) {
      receiverNewStatus = 'missed';
    }
    
    // CASE: Receiver declined -> cả 2 declined
    if (status == 'declined' && auth.currentUser!.uid == receiverUid) {
      callerNewStatus = 'declined';
      receiverNewStatus = 'declined';
    }
    
    // Nếu status hiện tại đã là trạng thái kết thúc, không update nữa
    if (currentStatus == 'cancelled' || currentStatus == 'missed' || 
        currentStatus == 'ended' || currentStatus == 'declined' || 
        currentStatus == 'timeout') {
      print('⚠️ Call already $currentStatus, skipping update');
      return;
    }
    
    // 3. Cập nhật cho cả hai người
    final batch = db.batch();
    
    // Cho current user
    batch.update(
      db.collection("notification")
          .doc(auth.currentUser!.uid)
          .collection("call")
          .doc(callId),
      {'status': receiverNewStatus}
    );
    
    // Cho người còn lại
    final otherUserId = auth.currentUser!.uid == callerUid ? receiverUid : callerUid;
    final otherUserStatus = auth.currentUser!.uid == callerUid ? receiverNewStatus : callerNewStatus;
    
    batch.update(
      db.collection("notification")
          .doc(otherUserId)
          .collection("call")
          .doc(callId),
      {'status': otherUserStatus}
    );
    
    await batch.commit();
    print("✅ Updated call status: user=$receiverNewStatus, other=$otherUserStatus");
    
  } catch (e) {
    print("❌ Error updating call status: $e");
  }
}

  Future<void> deleteCall(String callId) async {
    if (auth.currentUser == null) return;
    try {
      await db
          .collection("notification")
          .doc(auth.currentUser!.uid)
          .collection("call")
          .doc(callId)
          .delete();
    } catch (e) {
      print("Error deleting call: $e");
    }
  }

  // CẬP NHẬT SHOW INCOMING CALL VỚI MEETING ID
  Future<void> showIncomingCall(String callId, String callerName, String callerPic, 
    String receiverId, String type, String meetingId) async {
  try {
    final currentUserUid = auth.currentUser?.uid;
    if (currentUserUid == null) return;
    
    print('🎯 Setting up incoming call: $callId');
    
    // ⭐⭐⭐ LẤY CALLER UID ĐỂ LISTEN
    final myCallDoc = await db
        .collection('notification')
        .doc(currentUserUid)
        .collection('call')
        .doc(callId)
        .get();
    
    if (!myCallDoc.exists) {
      print('❌ My call document not found');
      return;
    }
    
    final myData = myCallDoc.data() as Map<String, dynamic>;
    final callerUid = myData['callerUid']?.toString();
    
    if (callerUid == null) {
      print('❌ Caller UID not found');
      return;
    }
    
    // ⭐⭐⭐ LISTEN TRỰC TIẾP STATUS CỦA CALLER
    StreamSubscription? callerStatusSubscription;
    
    callerStatusSubscription = db
        .collection('notification')
        .doc(callerUid)  // ⭐⭐⭐ LISTEN TỪ CALLER DOCUMENT
        .collection('call')
        .doc(callId)
        .snapshots()
        .listen((doc) async {
          if (!doc.exists) return;
          
          final callerData = doc.data() as Map<String, dynamic>;
          final callerStatus = callerData['status']?.toString() ?? '';
          
          print('👂 Caller status update: $callerStatus');
          
          // ⭐⭐⭐ NẾU CALLER HỦY - TẮT CALLKIT NGAY
          if (callerStatus == 'cancelled' || callerStatus == 'ended') {
            print('🚨 CALLER CANCELLED! Ending CallKit immediately');
            await FlutterCallkitIncoming.endCall(callId);
            callerStatusSubscription?.cancel();
          }
        });
    
    // ⭐⭐⭐ AUTO CANCEL LISTENER SAU 1 PHÚT
    Timer(Duration(seconds: 60), () {
      callerStatusSubscription?.cancel();
      print('⏰ Caller status listener timeout');
    });
    
    final params = CallKitParams(
      id: callId,
      nameCaller: callerName,
      appName: "What's Up",
      avatar: callerPic,
      handle: type == "audio" ? 'Gọi thoại' : "Gọi video",
      type: type == "audio" ? 0 : 1,
      duration: 30000,
      textAccept: 'Chấp nhận',
      textDecline: 'Từ chối',
      extra: {
        'userId': currentUserUid,
        'receiverId': receiverId,
        'callType': type,
        'meetingId': meetingId,
      },
      android: AndroidParams(
        isCustomNotification: true,
        isShowLogo: true,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#0955fa',
        actionColor: '#4CAF50',
        incomingCallNotificationChannelName: "Cuộc gọi đến",
        missedCallNotificationChannelName: "Cuộc gọi nhỡ",
      ),
      ios: IOSParams(
        iconName: 'CallKitIcon',
        handleType: 'generic',
        supportsVideo: true,
        maximumCallGroups: 2,
        audioSessionActive: true,
      ),
    );

    print('📞 Showing CallKit...');
    await FlutterCallkitIncoming.showCallkitIncoming(params);
    print('✅ CallKit shown');
    
  } catch (e) {
    print('❌ Error showing incoming call: $e');
  }
}
// Thêm vào CallController.dart
Stream<List<CallModel>> getCallHistory() {
  final user = auth.currentUser;
  if (user == null) return Stream.value([]);

  return db
      .collection("notification")
      .doc(user.uid)
      .collection("call")
      .orderBy("createdAt", descending: true)
      .limit(50) // Giới hạn 50 cuộc gọi gần nhất
      .snapshots()
      .map((snapshot) => snapshot.docs
          .map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return CallModel.fromJson({
              ...data,
              'id': doc.id,
            });
          })
          .toList());
}
Future<void> _retryShowIncomingCall(String callId, String callerName, String callerPic, 
    String receiverId, String type, String meetingId) async {
  try {
    final params = CallKitParams(
      id: "$callId-retry", 
      nameCaller: callerName,
      appName: "What's Up",
      avatar: callerPic,
      handle: type == "audio" ? 'Gọi thoại' : "Gọi video",
      type: type == "audio" ? 0 : 1,
      duration: 30000,
      textAccept: 'Chấp nhận',
      textDecline: 'Từ chối',
      extra: {
        'userId': auth.currentUser?.uid,
        'receiverId': receiverId,
        'callType': type,
        'meetingId': meetingId,
        'originalCallId': callId, // ⭐⭐⭐ LƯU ID GỐC
      },
      android: AndroidParams(
        isCustomNotification: true,
        isShowLogo: true,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#0955fa',
        actionColor: '#4CAF50',
        incomingCallNotificationChannelName: "Cuộc gọi đến",
        missedCallNotificationChannelName: "Cuộc gọi nhỡ",
      ),
      ios: IOSParams(
        iconName: 'CallKitIcon',
        handleType: 'generic',
        supportsVideo: true,
        maximumCallGroups: 2,
        audioSessionActive: true,
      ),
    );
    
    await FlutterCallkitIncoming.showCallkitIncoming(params);
    print('✅ Retry successful - CallKit UI shown');
  } catch (e) {
    print('❌ Retry failed: $e');
  }
}

  Future<void> endCall(String callId) async {
    await FlutterCallkitIncoming.endCall(callId);
  }

  Future<void> showMissedCallNotification(String callerName) async {
    final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
    
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails('missed_call_channel', 'Cuộc gọi nhỡ',
            importance: Importance.max,
            priority: Priority.high,
            showWhen: true);
    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);

    await flutterLocalNotificationsPlugin.show(
      0,
      'Cuộc gọi nhỡ',
      'Bạn có cuộc gọi nhỡ từ $callerName',
      platformChannelSpecifics,
    );
  }

  @override
  void onClose() {
    print('🔚 CallController closing - Instance: ${hashCode}');
    
    // CHỈ HỦY NẾU ĐÂY LÀ INSTANCE HIỆN TẠI
    if (_instance == this) {
      _incomingCallSub?.cancel();
      _navigationTimer?.cancel();
      _clearPendingMeeting();
      _instance = null;
    }
    
    super.onClose();
  }
}