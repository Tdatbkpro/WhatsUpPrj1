import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:whats_up/Model/CallModel.dart';
import 'package:whats_up/Pages/Profile/ProfilePage.dart';
import 'package:whats_up/Pages/Chat/ChatPage.dart';
import 'package:whats_up/Model/User.dart';

class CallTile extends StatelessWidget {
  final CallModel call;
  final String currentUserId;
  final VoidCallback onTap;

  const CallTile({
    Key? key,
    required this.call,
    required this.currentUserId,
    required this.onTap,
  }) : super(key: key);

  // Xác định loại cuộc gọi (gọi đi/gọi đến)
  bool get isOutgoing => call.callerUid == currentUserId;
  
  // Xác định người dùng ở đầu kia
  String get otherUserName => isOutgoing ? (call.receiverName ?? "Người nhận") : (call.callerName ?? "Người gọi");
  String? get otherUserPic => isOutgoing ? call.receiverPic : call.callerPic;
  String? get otherUserId => isOutgoing ? call.receiverUid : call.callerUid;
  
  // Xác định trạng thái cuộc gọi
  String get callStatusText {
    switch (call.status?.toLowerCase()) {
      case 'accepted':
        return isOutgoing ? 'Đã gọi' : 'Đã nhận';
      case 'declined':
        return isOutgoing ? 'Bị từ chối' : 'Đã từ chối';
      case 'missed':
        return isOutgoing ? 'Không nghe máy' : 'Cuộc gọi nhỡ';
      case 'cancelled':
        return 'Đã hủy';
      case 'ended':
        return 'Đã kết thúc';
      case 'timeout':
        return 'Không trả lời';
      case 'ringing':
      case 'dialing':
        return 'Đang đổ chuông...';
      default:
        return 'Không xác định';
    }
  }
  
  // Màu sắc dựa trên trạng thái
  Color get statusColor {
    switch (call.status?.toLowerCase()) {
      case 'accepted':
      case 'ended':
        return Colors.green;
      case 'declined':
      case 'missed':
      case 'cancelled':
      case 'timeout':
        return Colors.red;
      case 'ringing':
      case 'dialing':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }
  
  // Icon dựa trên loại và trạng thái
  IconData get callIcon {
    return call.type?.toLowerCase() == 'video' ? Icons.videocam : Icons.call;
  }
  
  // Format thời gian từ createdAt
  String get formattedTime {
    if (call.createdAt == null) return '';
    
    try {
      final date = call.createdAt!.toDate();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateDay = DateTime(date.year, date.month, date.day);
      
      if (dateDay == today) {
        return 'Hôm nay, ${DateFormat('HH:mm').format(date)}';
      } else if (dateDay == yesterday) {
        return 'Hôm qua, ${DateFormat('HH:mm').format(date)}';
      } else {
        return DateFormat('dd/MM, HH:mm').format(date);
      }
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => _showCallOptions(context),
        borderRadius: BorderRadius.circular(12),
        splashColor: Colors.white.withOpacity(0.1),
        highlightColor: Colors.white.withOpacity(0.05),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withOpacity(0.1),
                width: 0.5,
              ),
            ),
          ),
          child: Row(
            children: [
              // Avatar người dùng
              _buildUserAvatar(context),
              const SizedBox(width: 12),
              
              // Thông tin cuộc gọi
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            otherUserName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          formattedTime,
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          isOutgoing ? Icons.call_made : Icons.call_received,
                          size: 12,
                          color: statusColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            callStatusText,
                            style: TextStyle(
                              fontSize: 12,
                              color: statusColor,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          callIcon,
                          size: 14,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserAvatar(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (otherUserId != null) {
          final otherUser = User(
            id: otherUserId!,
            name: otherUserName,
            profileImage: otherUserPic,
          );
          Get.to(() => Profilepage(userInfo: otherUser));
        }
      },
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
          border: Border.all(
            color: statusColor.withOpacity(0.3),
            width: 1.5,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: otherUserPic != null && otherUserPic!.isNotEmpty
              ? Image.network(
                  otherUserPic!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Center(
                      child: Text(
                        otherUserName[0].toUpperCase(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    );
                  },
                )
              : Center(
                  child: Text(
                    otherUserName[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  void _showCallOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: Colors.grey[800],
                      backgroundImage: otherUserPic != null
                          ? NetworkImage(otherUserPic!)
                          : null,
                      child: otherUserPic == null
                          ? Text(
                              otherUserName[0].toUpperCase(),
                              style: const TextStyle(color: Colors.white),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            otherUserName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            callStatusText,
                            style: TextStyle(
                              fontSize: 12,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              
              Divider(height: 1, color: Colors.white.withOpacity(0.1)),
              
              // Options
              _buildOptionTile(
                icon: Icons.chat,
                title: 'Nhắn tin',
                onTap: () {
                  Get.back();
                  if (otherUserId != null) {
                    final otherUser = User(
                      id: otherUserId!,
                      name: otherUserName,
                      profileImage: otherUserPic,
                    );
                    Get.to(() => Chatpage(user: otherUser));
                  }
                },
              ),
              
              if (otherUserId != null)
                _buildOptionTile(
                  icon: Icons.person,
                  title: 'Xem trang cá nhân',
                  onTap: () {
                    Get.back();
                    final otherUser = User(
                      id: otherUserId!,
                      name: otherUserName,
                      profileImage: otherUserPic,
                    );
                    Get.to(() => Profilepage(userInfo: otherUser));
                  },
                ),
              
              _buildOptionTile(
                icon: Icons.delete,
                title: 'Xóa lịch sử cuộc gọi',
                color: Colors.red,
                onTap: () {
                  Get.back();
                  _showDeleteConfirmation(context);
                },
              ),
              
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOptionTile({
    required IconData icon,
    required String title,
    Color? color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, size: 20, color: color ?? Colors.white.withOpacity(0.8)),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          color: color ?? Colors.white.withOpacity(0.8),
        ),
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minLeadingWidth: 24,
      tileColor: Colors.transparent,
    );
  }

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text(
          'Xóa cuộc gọi?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        content: const Text(
          'Bạn có chắc chắn muốn xóa cuộc gọi này khỏi lịch sử?',
          style: TextStyle(
            fontSize: 14,
            color: Colors.white70,
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text(
              'Hủy',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white70,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              // TODO: Implement delete call
              Get.snackbar(
                'Thành công',
                'Đã xóa cuộc gọi',
                snackPosition: SnackPosition.BOTTOM,
                duration: const Duration(seconds: 2),
                backgroundColor: Colors.green,
                colorText: Colors.white,
              );
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text(
              'Xóa',
              style: TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}