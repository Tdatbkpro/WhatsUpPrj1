// lib/Pages/Profile/Widget/UserProfile.dart
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Animation/lottie_animation.dart';
import 'package:whats_up/Api/MeetingApi.dart';
import 'package:whats_up/Config/Images.dart';
import 'package:whats_up/Controller/AuthController.dart';
import 'package:whats_up/Controller/CallController.dart';
import 'package:whats_up/Controller/ContactController.dart';
import 'package:whats_up/Controller/ProfileController.dart';
import 'package:whats_up/Model/ContactModel.dart';
import 'package:whats_up/Model/MeetingDetail.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Pages/Call/MeetingPage.dart';
import 'package:whats_up/Pages/Chat/ChatPage.dart';
import 'package:whats_up/Pages/Chat/Widgets/AvatarProfile.dart';

class Userprofile extends StatelessWidget {
  final User userInfo;
  const Userprofile({super.key, required this.userInfo});

  @override
  Widget build(BuildContext context) {
    Authcontroller authcontroller = Get.put(Authcontroller());
    Profilecontroller profilecontroller = Get.put(Profilecontroller());
    ContactController contactController = Get.put(ContactController());
    CallController callController = Get.put(CallController());

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: EdgeInsets.all(20),
      child: Column(
        children: [
          // Profile Header
          _buildProfileHeader(context, profilecontroller, isDark),

          SizedBox(height: 24),

          // Action Buttons Section
          _buildActionButtonsSection(
            context,
            profilecontroller,
            callController,
          ),

          SizedBox(height: 24),

          // Friend Action Section
           _buildFriendActionSection(context, authcontroller.auth.currentUser!.uid , contactController),
        ],
      ),
    );
  }

  Widget _buildProfileHeader(
    BuildContext context,
    Profilecontroller profilecontroller,
    bool isDark,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [
                  Colors.blueGrey.shade800.withOpacity(0.8),
                  Colors.blueGrey.shade900,
                ]
              : [Colors.white, Colors.grey.shade50],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: Offset(0, 4),
            spreadRadius: 1,
          ),
        ],
      ),
      padding: EdgeInsets.all(32),
      child: Column(
        children: [
          // Avatar with shadow
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 15,
                  spreadRadius: 2,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Avatarprofile(
              radius: 60,
              width: 4,
              ImgaeUrl: userInfo.profileImage,
            ),
          ),

          SizedBox(height: 20),

          // Name
          Text(
            userInfo.name ?? "Người dùng",
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 28,
              letterSpacing: 0.5,
            ),
            textAlign: TextAlign.center,
          ),

          SizedBox(height: 4),

          // Email
          Text(
            userInfo.email ?? "email@example.com",
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),

          // Bio (nếu có)
          if (userInfo.bio != null && userInfo.bio!.isNotEmpty) ...[
            SizedBox(height: 12),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface.withOpacity(0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.1),
                ),
              ),
              child: Text(
                userInfo.bio!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.6),
                  fontStyle: FontStyle.italic,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],

          // Status indicator
          SizedBox(height: 16),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.green,
                  ),
                ),
                SizedBox(width: 8),
                Text(
                  "Online",
                  style: TextStyle(
                    color: Colors.green,
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtonsSection(
    BuildContext context,
    Profilecontroller profilecontroller,
    CallController callController,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Kết nối",
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontSize: 18,
            ),
          ),

          SizedBox(height: 16),

          // Main Action Buttons Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildCallActionButton(
                context: context,
                icon: Icons.call,
                label: "Gọi thoại",
                color: Colors.green,
                onTap: () => _handleVoiceCall(
                  context,
                  profilecontroller,
                  callController,
                ),
                gradient: LinearGradient(
                  colors: [Color(0xFF00C853), Color(0xFF64DD17)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),

              _buildCallActionButton(
                context: context,
                icon: Icons.videocam,
                label: "Video Call",
                color: Colors.purple,
                onTap: () => _handleVideoCall(
                  context,
                  profilecontroller,
                  callController,
                ),
                gradient: LinearGradient(
                  colors: [Color(0xFFAA00FF), Color(0xFFE040FB)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),

              _buildCallActionButton(
                context: context,
                icon: Icons.chat_bubble,
                label: "Nhắn tin",
                color: Colors.blue,
                onTap: () {
                  Get.to(Chatpage(user: userInfo));
                },
                gradient: LinearGradient(
                  colors: [Color(0xFF2196F3), Color(0xFF03A9F4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ],
          ),

          SizedBox(height: 20),

          // Join Meeting Option
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface.withOpacity(0.5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
            ),
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.meeting_room, color: Colors.orange, size: 20),
                    SizedBox(width: 8),
                    Text(
                      "Tham gia meeting",
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                        decoration: InputDecoration(
                          hintText: "Nhập Meeting ID",

                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Theme.of(context).colorScheme.background,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        controller: TextEditingController(),
                      ),
                    ),

                    SizedBox(width: 12),

                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFFF9800), Color(0xFFFF5722)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
                        onPressed: () async {
                          _handleJoinMeeting(context, profilecontroller);
                        },
                        icon: Icon(
                          Icons.arrow_forward,
                          color: Colors.white,
                          size: 20,
                        ),
                        tooltip: "Tham gia",
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFriendActionSection(
    BuildContext context,
    String id,
    ContactController contactController,
  ) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      padding: EdgeInsets.all(20),
      child: StreamBuilder<Contact?>(
        stream: contactController.getContactBetweenUsers(
          currentUserId: id,
          otherUserId: userInfo.id!,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: LottieAnimation(
                size: Size(60, 60),
                type: "circle_loading",
              ),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Text(
                "Đã có lỗi xảy ra",
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.red),
              ),
            );
          }

          final contact = snapshot.data;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Bạn bè",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),

              SizedBox(height: 16),

              if (contact == null)
                _buildFriendButton(
                  context: context,
                  icon: Icons.person_add,
                  label: "Kết bạn",
                  color: Colors.blue,
                  onTap: () {
                    contactController.sendFriendRequest(
                      senderId: id,
                      receiverId: userInfo.id!,
                    );
                  },
                  gradient: LinearGradient(
                    colors: [Colors.blue, Colors.lightBlue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                )
              else if (contact.status == ContactStatus.accepted)
                _buildFriendButton(
                  context: context,
                  icon: Icons.person_remove,
                  label: "Xóa bạn bè",
                  color: Colors.red,
                  onTap: () {
                    contactController.unfriend(userInfo.id!);
                  },
                  gradient: LinearGradient(
                    colors: [Colors.red, Colors.redAccent],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                )
              else if (contact.status == ContactStatus.pending &&
                  contact.senderId == id)
                _buildFriendButton(
                  context: context,
                  icon: Icons.pending,
                  label: "Hủy yêu cầu",
                  color: Colors.orange,
                  onTap: () {
                    contactController.cancelRequest(userInfo.id!);
                  },
                  gradient: LinearGradient(
                    colors: [Colors.orange, Colors.deepOrange],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _buildFriendButton(
                        context: context,
                        icon: Icons.cancel,
                        label: "Từ chối",
                        color: Colors.red,
                        onTap: () {
                          contactController.unfriend(userInfo.id!);
                        },
                        gradient: LinearGradient(
                          colors: [Colors.red, Colors.redAccent],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: _buildFriendButton(
                        context: context,
                        icon: Icons.check_circle,
                        label: "Chấp nhận",
                        color: Colors.green,
                        onTap: () {
                          contactController.acceptFriendRequest(userInfo.id!);
                        },
                        gradient: LinearGradient(
                          colors: [Colors.green, Colors.lightGreen],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCallActionButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required Gradient gradient,
  }) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 10,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(20),
              child: Center(child: Icon(icon, color: Colors.white, size: 28)),
            ),
          ),
        ),
        SizedBox(height: 8),
        Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w500,
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Widget _buildFriendButton({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    required Gradient gradient,
  }) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.2),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 20),
              SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Voice Call Handler
  Future<void> _handleVoiceCall(
    BuildContext context,
    Profilecontroller profilecontroller,
    CallController callController,
  ) async {
    try {
      final caller = profilecontroller.currentUser.value;
      final receiver = userInfo;

      // Tạo cuộc gọi voice
      final result = await callController.callAction(receiver, caller, "audio");

      print('🎯 Voice call action result: $result');

      if (result == "error" || result == "busy") {
        Get.snackbar(
          "Lỗi",
          result == "busy" ? "Người dùng đang bận" : "Không thể tạo cuộc gọi",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      if (result.startsWith("conflict:")) {
        final conflictMeetingId = result.split(":")[1];
        print('🔄 Voice call conflict - joining meeting: $conflictMeetingId');

        final meetingDetail = Meetingdetail(
          hostId: '',
          hostName: 'Meeting',
          id: conflictMeetingId,
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MeetingPage(
              meetingDetail: meetingDetail,
              meetingId: conflictMeetingId,
              name: caller.name!,
              isInitiator: true,
            ),
          ),
        );
      } else {
        final meetingId = result;

        Get.snackbar(
          "Thành công",
          "Đang gọi thoại...",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );

        final meetingDetail = Meetingdetail(
          hostId: caller.id,
          hostName: caller.name ?? 'Host',
          id: meetingId,
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MeetingPage(
              meetingDetail: meetingDetail,
              meetingId: meetingId,
              name: caller.name ?? "",
              isInitiator: true,
            ),
          ),
        );
      }
    } catch (e) {
      print('❌ Error starting voice call: $e');
      Get.snackbar(
        "Lỗi",
        "Không thể thực hiện cuộc gọi thoại",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  // Video Call Handler
  Future<void> _handleVideoCall(
    BuildContext context,
    Profilecontroller profilecontroller,
    CallController callController,
  ) async {
    try {
      final caller = profilecontroller.currentUser.value;
      final receiver = userInfo;

      final result = await callController.callAction(receiver, caller, "video");

      print('🎯 Video call action result: $result');

      if (result == "error" || result == "busy") {
        Get.snackbar(
          "Lỗi",
          result == "busy" ? "Người dùng đang bận" : "Không thể tạo cuộc gọi",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      if (result.startsWith("conflict:")) {
        final conflictMeetingId = result.split(":")[1];
        print('🔄 Video call conflict - joining meeting: $conflictMeetingId');

        final meetingDetail = Meetingdetail(
          hostId: '',
          hostName: 'Meeting',
          id: conflictMeetingId,
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MeetingPage(
              meetingDetail: meetingDetail,
              meetingId: conflictMeetingId,
              name: caller.name!,
              isInitiator: true,
            ),
          ),
        );
      } else {
        final meetingId = result;

        Get.snackbar(
          "Thành công",
          "Đang gọi video...",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );

        final meetingDetail = Meetingdetail(
          hostId: caller.id,
          hostName: caller.name ?? 'Host',
          id: meetingId,
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MeetingPage(
              meetingDetail: meetingDetail,
              meetingId: meetingId,
              name: caller.name ?? "",
              isInitiator: true,
            ),
          ),
        );
      }
    } catch (e) {
      print('❌ Error starting video call: $e');
      Get.snackbar(
        "Lỗi",
        "Không thể thực hiện cuộc gọi video",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  // Join Meeting Handler
  Future<void> _handleJoinMeeting(
    BuildContext context,
    Profilecontroller profilecontroller,
  ) async {
    final meetingId = await showDialog<String>(
      context: context,
      builder: (context) {
        final controller = TextEditingController();
        return AlertDialog(
          title: Text(
            "Tham gia Meeting",
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: "Nhập Meeting ID",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: Icon(Icons.meeting_room),
                ),
              ),
              SizedBox(height: 8),
              Text(
                "Nhập ID meeting để tham gia cuộc họp",
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Hủy", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text),
              child: Text("Tham gia"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        );
      },
    );

    if (meetingId != null && meetingId.isNotEmpty) {
      try {
        final meetingData = await joinMeeting(meetingId);

        if (meetingData != null) {
          final meetingDetail = Meetingdetail(
            hostId: meetingData['data']['hostId'] ?? 'unknown',
            hostName: meetingData['data']['hostName'] ?? 'Unknown User',
            id: meetingId,
          );

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MeetingPage(
                meetingDetail: meetingDetail,
                meetingId: meetingId,
                name: profilecontroller.currentUser.value.name!,
                isInitiator: false,
              ),
            ),
          );
        } else {
          Get.snackbar(
            "Lỗi",
            "Meeting không tồn tại",
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } catch (e) {
        Get.snackbar(
          "Lỗi",
          "Không thể tham gia meeting: $e",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    }
  }
}
