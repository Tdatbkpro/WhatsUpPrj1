// models/notification_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class AppNotification {
  String id;
  String type; // 'friend_request', 'call_incoming', 'message', 'group_invite'
  String title;
  String body;
  String? senderId;
  String? senderName;
  String? senderAvatar;
  String? receiverId;
  String? callId;
  String? meetingId;
  String? groupId;
  DateTime timestamp;
  bool isRead;
  bool isDelivered;
  Map<String, dynamic>? extraData;

  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.senderId,
    this.senderName,
    this.senderAvatar,
    this.receiverId,
    this.callId,
    this.meetingId,
    this.groupId,
    required this.timestamp,
    this.isRead = false,
    this.isDelivered = false,
    this.extraData,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] ?? '',
      type: json['type'] ?? 'system',
      title: json['title'] ?? 'Thông báo',
      body: json['body'] ?? '',
      senderId: json['senderId'],
      senderName: json['senderName'],
      senderAvatar: json['senderAvatar'],
      receiverId: json['receiverId'],
      callId: json['callId'],
      meetingId: json['meetingId'],
      groupId: json['groupId'],
      timestamp: json['timestamp'] != null 
          ? (json['timestamp'] as Timestamp).toDate()
          : DateTime.now(),
      isRead: json['isRead'] ?? false,
      isDelivered: json['isDelivered'] ?? false,
      extraData: json['extraData'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'title': title,
      'body': body,
      'senderId': senderId,
      'senderName': senderName,
      'senderAvatar': senderAvatar,
      'receiverId': receiverId,
      'callId': callId,
      'meetingId': meetingId,
      'groupId': groupId,
      'timestamp': Timestamp.fromDate(timestamp),
      'isRead': isRead,
      'isDelivered': isDelivered,
      'extraData': extraData,
    };
  }

  IconData get icon {
    switch (type) {
      case 'friend_request':
        return Icons.person_add;
      case 'friend_request_accepted':
        return Icons.check_box_outlined;
      case 'friend_request_rejected':
        return Icons.person_remove;
      case 'call_incoming':
        return Icons.call_received;
      case 'call_missed':
        return Icons.call_missed;
      case 'call_ended':
        return Icons.call_end;
      case 'message':
        return Icons.message;
      case 'group_invite':
        return Icons.group_add;
      default:
        return Icons.notifications;
    }
  }

  Color get color {
    switch (type) {
      case 'friend_request':
        return Colors.blue;
      case 'friend_request_accepted':
        return Colors.green;
      case 'call_incoming':
        return Colors.green;
      case 'call_missed':
        return Colors.orange;
      case 'message':
        return Colors.purple;
      default:
        return Colors.grey;
    }
  }
}