// screens/notification_screen.dart
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:whats_up/Model/NotificationModel.dart';
import 'package:whats_up/Services/NotificationService.dart';

class NotificationScreen extends StatefulWidget {
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final NotificationService _notificationService = NotificationService();
  final List<AppNotification> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _listenToNotifications();
  }

  Future<void> _loadNotifications() async {
    try {
      setState(() => _isLoading = true);
      
      // Get unread count
      _unreadCount = await _notificationService.getUnreadCount();
      
      // Listen to notifications stream
      _notificationService.getUserNotifications().listen((notifications) {
        setState(() {
          _notifications.clear();
          _notifications.addAll(notifications);
          _unreadCount = notifications.where((n) => !n.isRead).length;
          _isLoading = false;
        });
      });
    } catch (e) {
      print('❌ Error loading notifications: $e');
      setState(() => _isLoading = false);
    }
  }

  void _listenToNotifications() {
    // Listen for real-time notifications
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      print('📱 Real-time notification received');
      _loadNotifications(); // Refresh list
    });
  }

  Future<void> _markAsRead(String notificationId) async {
    await _notificationService.markAsRead(notificationId);
    setState(() {
      _unreadCount--;
    });
  }

  Future<void> _markAllAsRead() async {
    await _notificationService.markAllAsRead();
    setState(() {
      _unreadCount = 0;
    });
  }

  void _handleNotificationTap(AppNotification notification) {
    // Mark as read
    if (!notification.isRead) {
      _markAsRead(notification.id);
    }

    // Handle based on type
    switch (notification.type) {
      case 'friend_request':
        _handleFriendRequestTap(notification);
        break;
      case 'call_incoming':
      case 'call_missed':
        _handleCallNotificationTap(notification);
        break;
      case 'group_invite':
        _handleGroupInviteTap(notification);
        break;
      default:
        // Show details
        _showNotificationDetails(notification);
    }
  }

  void _handleFriendRequestTap(AppNotification notification) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Yêu cầu kết bạn'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (notification.senderAvatar != null && notification.senderAvatar!.isNotEmpty)
              CircleAvatar(
                radius: 40,
                backgroundImage: NetworkImage(notification.senderAvatar!),
              ),
            SizedBox(height: 16),
            Text(
              '${notification.senderName} muốn kết bạn với bạn',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
              // Call controller to reject
              // Get.find<ContactController>().rejectFriendRequest(notification.senderId!);
            },
            child: Text('Từ chối', style: TextStyle(color: Colors.red)),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              // Call controller to accept
              // Get.find<ContactController>().acceptFriendRequest(notification.senderId!);
            },
            child: Text('Chấp nhận', style: TextStyle(color: Colors.green)),
          ),
        ],
      ),
    );
  }

  void _handleCallNotificationTap(AppNotification notification) {
    if (notification.type == 'call_missed') {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Cuộc gọi nhỡ'),
          content: Text('${notification.senderName} đã gọi bạn nhưng bạn không trả lời'),
          actions: [
            TextButton(
              onPressed: () => Get.back(),
              child: Text('ĐÓNG'),
            ),
            TextButton(
              onPressed: () {
                Get.back();
                // Call back
                // Get.find<CallController>().callAction(...);
              },
              child: Text('GỌI LẠI'),
            ),
          ],
        ),
      );
    }
  }

  void _handleGroupInviteTap(AppNotification notification) {
    // Navigate to group screen
  }

  void _showNotificationDetails(AppNotification notification) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(notification.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(notification.body),
            SizedBox(height: 16),
            Text(
              DateFormat('HH:mm dd/MM/yyyy').format(notification.timestamp),
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text('ĐÓNG'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text('Thông báo'),
            if (_unreadCount > 0) ...[
              SizedBox(width: 8),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$_unreadCount',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (_unreadCount > 0)
            IconButton(
              icon: Icon(Icons.mark_email_read),
              onPressed: _markAllAsRead,
              tooltip: 'Đánh dấu tất cả đã đọc',
            ),
          IconButton(
            icon: Icon(Icons.refresh),
            onPressed: _loadNotifications,
            tooltip: 'Làm mới',
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : _notifications.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.notifications_none,
                        size: 80,
                        color: Colors.grey[300],
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Không có thông báo',
                        style: TextStyle(
                          fontSize: 18,
                          color: Colors.grey[600],
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Thông báo mới sẽ xuất hiện ở đây',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: _notifications.length,
                  itemBuilder: (context, index) {
                    final notification = _notifications[index];
                    return NotificationItem(
                      notification: notification,
                      onTap: () => _handleNotificationTap(notification),
                      onMarkAsRead: () => _markAsRead(notification.id),
                    );
                  },
                ),
    );
  }
}

class NotificationItem extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onMarkAsRead;

  const NotificationItem({
    Key? key,
    required this.notification,
    required this.onTap,
    required this.onMarkAsRead,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: notification.color.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(
          notification.icon,
          color: notification.color,
          size: 20,
        ),
      ),
      title: Text(
        notification.title,
        style: TextStyle(
          fontWeight: notification.isRead ? FontWeight.normal : FontWeight.bold,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(notification.body),
          SizedBox(height: 4),
          Text(
            _formatTimeAgo(notification.timestamp),
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
      trailing: !notification.isRead
          ? IconButton(
              icon: Icon(Icons.circle, size: 10, color: Colors.blue),
              onPressed: onMarkAsRead,
              tooltip: 'Đánh dấu đã đọc',
            )
          : null,
    );
  }

  String _formatTimeAgo(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inDays > 30) {
      return DateFormat('dd/MM/yyyy').format(time);
    } else if (difference.inDays > 0) {
      return '${difference.inDays} ngày trước';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} giờ trước';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} phút trước';
    } else {
      return 'Vừa xong';
    }
  }
}