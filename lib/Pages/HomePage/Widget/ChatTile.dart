// ChatTile.dart - Phiên bản hiện đại
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Controller/AuthController.dart';
import 'package:whats_up/Controller/ChatController.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Pages/Chat/ChatPage.dart';
import 'package:whats_up/Pages/Chat/Widgets/AvatarProfile.dart';
import 'package:whats_up/Pages/Profile/ProfilePage.dart';

class Chattile extends StatefulWidget {
  final String imageUrl;
  final String userName;
  final String lastChat;
  final String lastTime;
  final User userInfo;
  final int isUnSeen;
  
  const Chattile({
    super.key,
    required this.imageUrl,
    required this.userName,
    required this.lastChat,
    required this.lastTime, 
    required this.userInfo, 
    required this.isUnSeen,
  });

  @override
  State<Chattile> createState() => _ChattileState();
}

class _ChattileState extends State<Chattile> {
  final Authcontroller authcontroller = Authcontroller();
  ChatController chatController = ChatController();
  final RxString lastSeenText = ''.obs;
  Timer? _refreshTimer;
  
  @override
  void initState() {
    super.initState();
    chatController.markAsReceived(widget.userInfo.id!);
    updateLastSeen();
    _refreshTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if(mounted) {
        updateLastSeen();
      }
    });
  }

  void updateLastSeen() {
    final parsedTime = DateTime.tryParse(widget.lastTime);
    lastSeenText.value = authcontroller.getUserStatusText(parsedTime);
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Get.to(() => Chatpage(user: widget.userInfo));
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: widget.isUnSeen > 0 
              ? Theme.of(context).colorScheme.primary.withOpacity(0.05)
              : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).dividerColor.withOpacity(0.1),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(widget.isUnSeen > 0 ? 0.08 : 0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Avatar với badge
              Stack(
                children: [
                  InkWell(
                    onTap: () {
                      Get.to(() => Profilepage(userInfo: widget.userInfo));
                    },
                    child: Avatarprofile(
                      radius: 26,
                      width: 2.5,
                      ImgaeUrl: widget.imageUrl,
                    ),
                  ),
                  // Dot trạng thái online
                  if (lastSeenText.value == "Đang hoạt động")
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).colorScheme.surface,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 16),
              
              // Thông tin chat
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.userName,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: widget.isUnSeen > 0 ? FontWeight.w600 : FontWeight.w500,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.isUnSeen > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              widget.isUnSeen > 99 ? '99+' : widget.isUnSeen.toString(),
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 10,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.lastChat,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: widget.isUnSeen > 0 
                                ? Theme.of(context).colorScheme.onSurface
                                : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                              fontWeight: widget.isUnSeen > 0 ? FontWeight.w500 : FontWeight.normal,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Obx(() => Text(
                          lastSeenText.value == "Đang hoạt động" 
                            ? "Vừa xong" 
                            : lastSeenText.value,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                            fontSize: 11,
                          ),
                        )),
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

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }
}