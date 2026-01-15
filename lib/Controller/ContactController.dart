import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:whats_up/Model/ContactModel.dart';
import 'package:whats_up/Model/NotificationModel.dart';
import 'package:whats_up/Services/NetworkService.dart';
import 'package:whats_up/Services/NotificationService.dart';

class ContactController extends GetxController {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final auth = FirebaseAuth.instance;
  final contacts = <Contact>[].obs;
  
  // Server URL - thay bằng URL server Node.js của bạn
  String? _cachedServerUrl;
  
  // Lấy server URL từ NetworkService
  Future<String> _getServerUrl() async {
    if (_cachedServerUrl == null) {
      final url = await NetworkService.getServerUrl();
      if (url == null) {
        throw Exception('Server URL chưa được cấu hình. Vui lòng cấu hình server trước.');
      }
      _cachedServerUrl = url;
    }
    return _cachedServerUrl!;
  }
  
  // Lấy API URL cho contact
  Future<String> _getContactApiUrl(String endpoint) async {
    final serverUrl = await _getServerUrl();
    return "$serverUrl/api/contact/$endpoint";
  }
  String getContactId(String targetUserId) {
    String currentUserId = auth.currentUser!.uid;
    return (currentUserId.compareTo(targetUserId) > 0)
        ? "$currentUserId$targetUserId"
        : "$targetUserId$currentUserId";
  }

  Stream<Contact?> getContactBetweenUsers({
    required String currentUserId,
    required String otherUserId,
  }) {
    final contactId = getContactId(otherUserId);
    return _firestore
        .collection('contacts')
        .doc(contactId)
        .snapshots()
        .map((snapshot) {
          if (!snapshot.exists) return null;
          return Contact.fromJson(snapshot.data()!);
        });
  }

  /// Gửi yêu cầu kết bạn VÀ gửi notification
  Future<void> sendFriendRequest({
    required String senderId,
    required String receiverId,
  }) async {
    try {
      // 1. Get sender info
      final senderDoc = await _firestore.collection('user').doc(senderId).get();
      final senderData = senderDoc.data();
      
      if (senderData == null) return;
      
      final senderName = senderData['name'] ?? 'Người dùng';
      final senderAvatar = senderData['profileImage'] ?? '';
      
      // 2. Save contact to Firestore
      final contactId = getContactId(receiverId);
      final contact = Contact(
        id: contactId,
        senderId: senderId,
        receiverId: receiverId,
        createdAt: DateTime.now(),
        status: ContactStatus.pending,
      );
      
      await _firestore.collection('contacts').doc(contactId).set(contact.toJson());
      contacts.add(contact);
      
      // 3. Create notification
      final notification = AppNotification(
        id: 'friend_request_${senderId}_${receiverId}_${DateTime.now().millisecondsSinceEpoch}',
        type: 'friend_request',
        title: 'Yêu cầu kết bạn',
        body: '$senderName muốn kết bạn với bạn',
        senderId: senderId,
        senderName: senderName,
        senderAvatar: senderAvatar,
        receiverId: receiverId,
        timestamp: DateTime.now(),
      );
      
      // 4. Send notification via NotificationService
      await NotificationService().sendNotification(
        targetUserId: receiverId,
        notification: notification,
      );
      
      print('✅ Friend request sent with notification');
    } catch (e) {
      print('❌ Error sending friend request: $e');
      rethrow;
    }
  }

  /// Gửi notification friend request
  Future<void> _sendFriendRequestNotification({
    required String senderId,
    required String senderName,
    required String senderAvatar,
    required String receiverId,
  }) async {
    try {
      // Lấy FCM token của receiver
      final receiverDoc = await _firestore.collection('user').doc(receiverId).get();
      final receiverData = receiverDoc.data();
      
      final receiverFCMToken = receiverData?['fcmToken'] as String?;
      
      if (receiverFCMToken == null || receiverFCMToken.isEmpty) {
        print('⚠️ Người nhận không có FCM token');
        return;
      }
      
      final apiUrl = await _getContactApiUrl('send-friend-request-notification');
      // Gọi API server để gửi FCM
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'targetFCMToken': receiverFCMToken,
          'requestData': {
            'senderId': senderId,
            'senderName': senderName,
            'senderAvatar': senderAvatar,
            'requestId': '${senderId}_${receiverId}_${DateTime.now().millisecondsSinceEpoch}',
          }
        }),
      );
      
      if (response.statusCode == 200) {
        print('✅ Đã gửi notification thành công');
      } else {
        print('❌ Lỗi server khi gửi notification: ${response.statusCode}');
        print('Response: ${response.body}');
      }
    } catch (e) {
      print('❌ Lỗi network khi gửi notification: $e');
    }
  }

  /// Chấp nhận lời mời kết bạn VÀ gửi notification
  Future<void> acceptFriendRequest(String senderId) async {
    try {
      final currentUserId = auth.currentUser!.uid;
      final contactId = getContactId(senderId);
      
      // 1. Update contact status
      await _firestore.collection("contacts").doc(contactId).update({
        "status": ContactStatus.accepted.name,
      });
      
      // Update local
      final index = contacts.indexWhere((c) => c.id == contactId);
      if (index != -1) {
        contacts[index].status = ContactStatus.accepted;
        contacts.refresh();
      }
      
      // 2. Get acceptor info
      final acceptorDoc = await _firestore.collection('user').doc(currentUserId).get();
      final acceptorData = acceptorDoc.data();
      
      if (acceptorData != null) {
        final acceptorName = acceptorData['name'] ?? 'Người dùng';
        final acceptorAvatar = acceptorData['profileImage'] ?? '';
        
        // 3. Create acceptance notification for the requester
        final notification = AppNotification(
          id: 'friend_request_accepted_${currentUserId}_${senderId}_${DateTime.now().millisecondsSinceEpoch}',
          type: 'friend_request_accepted',
          title: 'Yêu cầu kết bạn được chấp nhận',
          body: '$acceptorName đã chấp nhận lời mời kết bạn',
          senderId: currentUserId,
          senderName: acceptorName,
          senderAvatar: acceptorAvatar,
          receiverId: senderId,
          timestamp: DateTime.now(),
        );
        
        // 4. Send notification to the original requester
        await NotificationService().sendNotification(
          targetUserId: senderId,
          notification: notification,
        );
      }
      
      print('✅ Friend request accepted with notification');
    } catch (e) {
      print("❌ Error accepting friend request: $e");
      rethrow;
    }
  }

  /// Gửi notification khi friend request được chấp nhận
  Future<void> _sendFriendResponseNotification({
    required String responsetorId,
    required String responsetorName,
    required String responsetorAvatar,
    required String requesterId,
    required String typeResponse,
  }) async {
    try {
      // Lấy FCM token của người gửi request
      final requesterDoc = await _firestore.collection('user').doc(requesterId).get();
      final requesterData = requesterDoc.data();
      
      final requesterFCMToken = requesterData?['fcmToken'] as String?;
      
      if (requesterFCMToken == null || requesterFCMToken.isEmpty) {
        print('⚠️ Người gửi request không có FCM token');
        return;
      }
      final apiUrl = await _getContactApiUrl('accept-friend-request-notification');
      // Gọi API server
      final response = await http.post(
        Uri.parse(apiUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'targetFCMToken': requesterFCMToken,
          'requestData': {
            'responsetorId': responsetorId,
            'responsetorName': responsetorName,
            'responsetorAvatar': responsetorAvatar,
            'typeResponse': typeResponse,
          }
        }),
      );
      
      if (response.statusCode == 200) {
        print('✅ Đã gửi notification chấp nhận thành công');
      } else {
        print('❌ Lỗi server: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Lỗi khi gửi notification chấp nhận: $e');
    }
  }

  /// Từ chối lời mời kết bạn
  Future<void> rejectFriendRequest(String senderId) async {
    String contactId = getContactId(senderId);
    final currentUserId = auth.currentUser!.uid;
    try {
      await _firestore.collection("contacts").doc(contactId).update({
        "status": ContactStatus.rejected.name
      });
      
      // Cập nhật local
      final index = contacts.indexWhere((c) => c.id == contactId);
      if (index != -1) {
        contacts[index].status = ContactStatus.rejected;
        contacts.refresh();
      }
      final rejectDoc  = await _firestore.collection('user').doc(currentUserId).get();
      final rejectData = rejectDoc.data();
      if (rejectData == null) {
        return;
      }
      await _sendFriendResponseNotification(
        responsetorId: currentUserId,
        responsetorName: rejectData['name'] ?? 'Người dùng',
        responsetorAvatar: rejectData['profileImage'] ?? '',
        requesterId: senderId,
        typeResponse: 'từ chối',
      );
      
      print('✅ Đã từ chối lời mời kết bạn');
    } catch (e) {
      print("❌ Error rejecting friend request: $e");
    }
  }

  /// Cập nhật trạng thái lời mời
  Future<void> updateStatus({
    required String contactId,
    required ContactStatus newStatus,
  }) async {
    try {
      await _firestore.collection('contacts').doc(contactId).update({
        'status': newStatus.name,
      });

      final index = contacts.indexWhere((c) => c.id == contactId);
      if (index != -1) {
        contacts[index].status = newStatus;
        contacts.refresh();
      }
    } catch (e) {
      print("❌ Error updating contact status: $e");
    }
  }

  /// Kiểm tra xem đã gửi lời mời chưa
  Future<bool> hasSentRequest(String senderId, String receiverId) async {
    final query = await _firestore
        .collection('contacts')
        .where('senderId', isEqualTo: senderId)
        .where('receiverId', isEqualTo: receiverId)
        .where('status', isEqualTo: ContactStatus.pending.name)
        .get();

    return query.docs.isNotEmpty;
  }
  
  Stream<bool> hasSentRequestStream(String senderId, String receiverId) {
    return _firestore
        .collection('contacts')
        .where('senderId', isEqualTo: senderId)
        .where('receiverId', isEqualTo: receiverId)
        .where('status', isEqualTo: ContactStatus.pending.name)
        .snapshots()
        .map((snapshot) => snapshot.docs.isNotEmpty);
  }

  /// Hủy kết bạn
  Future<void> unfriend(String otherUserId) async {
    final contactId = getContactId(otherUserId);
    try {
      final docRef = _firestore.collection("contacts").doc(contactId);
      final docSnapshot = await docRef.get();

      if (!docSnapshot.exists) {
        print("❌ Không tồn tại liên hệ với $otherUserId.");
        return;
      }

      await docRef.delete();
      contacts.removeWhere((c) => c.id == contactId);

      print("✅ Đã hủy kết bạn với $otherUserId");
    } catch (e) {
      print("❌ Lỗi khi hủy kết bạn: $e");
    }
  }

  /// Hủy lời mời đã gửi
  Future<void> cancelRequest(String contactId) async {
    try {
      await _firestore.collection('contacts').doc(contactId).delete();
      contacts.removeWhere((c) => c.id == contactId);
    } catch (e) {
      print("❌ Error cancelling request: $e");
    }
  }
}