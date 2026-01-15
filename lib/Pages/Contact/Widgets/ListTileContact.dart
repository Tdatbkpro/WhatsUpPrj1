import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Controller/ContactController.dart';
import 'package:whats_up/Model/ContactModel.dart';
import 'package:whats_up/Model/GroupChatModel.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Pages/Chat/Widgets/AvatarProfile.dart';
import 'package:whats_up/Pages/Group/Widget/DefaultAvatarGroup.dart';
import 'package:whats_up/Pages/Profile/ProfilePage.dart';

class Listtilecontact extends StatelessWidget {
  final int type; // 0: bạn bè, 1: nhóm, 2: gợi ý kết bạn
  final VoidCallback? onTap; // 👈 thêm onTap từ ngoài
  final User? user;
  final GroupChatModel? groupChatModel;

  const Listtilecontact({
    super.key,
    required this.type,
    this.onTap,
    this.user,
    this.groupChatModel, // 👈 thêm vào constructor
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      onTap: onTap, // 👈 truyền sự kiện tap từ ngoài
      leading: InkWell(
        child: user != null
            ? Avatarprofile(radius: 22, width: 1, ImgaeUrl: user!.profileImage)
            : (groupChatModel!.profileUrl == null
                  ? DefaultGroupAvatar(members: groupChatModel!.members!)
                  : Avatarprofile(
                      radius: 22,
                      width: 1,
                      ImgaeUrl: groupChatModel!.profileUrl,
                    )),
        onTap: () {
          user != null ? Get.to(Profilepage(userInfo: user!)) : null;
        },
      ),

      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            user == null
                ? groupChatModel!.name.toString()
                : user!.name.toString(),
            style: Theme.of(context).textTheme.bodyMedium!.copyWith(
              fontWeight: FontWeight.w500,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            user == null
                ? "Số thành viên: " + groupChatModel!.members!.length.toString()
                : "",
            style: Theme.of(context).textTheme.bodySmall!.copyWith(
              fontSize: 12,
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            user == null ? groupChatModel!.description ?? "" : user!.bio ?? "",
            style: Theme.of(context).textTheme.bodySmall!.copyWith(
              fontSize: 12,
              color: colorScheme.onSurface.withOpacity(0.6),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      trailing: _buildTrailing(context),
    );
  }

  Widget _buildTrailing(BuildContext context) {
    FirebaseAuth auth = FirebaseAuth.instance;
    ContactController contactController = Get.put(ContactController());
    final colorScheme = Theme.of(context).colorScheme;

    if (type == 0) {
      return IconButton(
        icon: const Icon(Icons.call, size: 20),
        color: colorScheme.primary,
        onPressed: () {},
      );
    } else if (type == 1) {
      return const SizedBox.shrink();
    } else {
      return StreamBuilder<Contact?>(
        stream: contactController.getContactBetweenUsers(
          currentUserId: auth.currentUser!.uid,
          otherUserId: user!.id!,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              ),
            );
          }

          final contact = snapshot.data;

          if (contact == null) {
            return ElevatedButton(
              onPressed: () {
                contactController.sendFriendRequest(
                  senderId: auth.currentUser!.uid,
                  receiverId: user!.id!,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              child: Text("Kết bạn", style: TextStyle(fontSize: 12)),
            );
          }

          final isCurrentUserSender = contact.senderId == auth.currentUser!.uid;

          switch (contact.status) {
            case ContactStatus.pending:
              if (isCurrentUserSender) {
                return OutlinedButton(
                  onPressed: () {
                    contactController.unfriend(user!.id!);
                  },
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.orange.withOpacity(0.5)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    "Đã gửi",
                    style: TextStyle(fontSize: 11, color: Colors.orange),
                  ),
                );
              } else {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        contactController.acceptFriendRequest(user!.id!);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        elevation: 0,
                      ),
                      child: Text("Chấp nhận", style: TextStyle(fontSize: 11)),
                    ),
                    const SizedBox(width: 4),
                    OutlinedButton(
                      onPressed: () {
                        contactController.unfriend(user!.id!);
                        contactController.rejectFriendRequest(user!.id!);
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        "Từ chối",
                        style: TextStyle(fontSize: 11, color: Colors.red),
                      ),
                    ),
                  ],
                );
              }

            case ContactStatus.accepted:
              return Icon(
                Icons.check_circle,
                color: colorScheme.primary,
                size: 20,
              );

            case ContactStatus.rejected:
              return const SizedBox.shrink();
          }
        },
      );
    }
  }
}
