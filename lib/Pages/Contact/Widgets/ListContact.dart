import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get/utils.dart';
import 'package:whats_up/Controller/ChatController.dart';
import 'package:whats_up/Controller/DbController.dart';
import 'package:whats_up/Model/ChatModel.dart';
import 'package:whats_up/Pages/Chat/ChatPage.dart';
import 'package:whats_up/Pages/Contact/Widgets/ListTileContact.dart';
import 'package:whats_up/Pages/Group/GroupChatPage.dart';

class ListContact extends StatefulWidget {
  const ListContact({super.key});

  @override
  State<ListContact> createState() => _ListContactState();
}

class _ListContactState extends State<ListContact> {
  Future<void> _refreshData() async {
    await Future.delayed(const Duration(seconds: 1));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {

    Dbcontroller dbcontroller = Get.put(Dbcontroller());
    ChatController chatController = Get.put(ChatController());
    final contacts = dbcontroller.friendList;
    
    final groups = dbcontroller.groupJoins;
    final suggestionContact = dbcontroller.notFriendList;

  return Obx(() {
    final totalItemCount = contacts.length + groups.length + suggestionContact.length + 3;
      if (!dbcontroller.isLoading.value) {
        return Center(
        child: CircularProgressIndicator(
          strokeWidth: 3,
          valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
        ),
      );
      }
    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        itemCount: totalItemCount,

        itemBuilder: (context, index) {

          if (index == 0) {
            return _buildSectionHeader("Bạn bè (${contacts.length})", context);
          } else if (index <= contacts.length) {
            final contact = contacts[index-1];
            
              final ChatController chatController = Get.put(ChatController());
              chatController.markAsReceived(contact.id!);

            return Listtilecontact(
                type: 0,
                user: contact, 
                onTap: () {
                    chatController.navigateToChat(contact);
                },
              );

          } else if (index == contacts.length + 1) {
            return _buildSectionHeader("Nhóm (${groups.length})", context);
          } else if (index <= contacts.length + 1 + groups.length) {          
            if ( groups[index - contacts.length - 2].memberRoles!.keys.contains(FirebaseAuth.instance.currentUser!.uid) )
              {
                final group = groups[index - contacts.length - 2];
                return Listtilecontact( type: 1, groupChatModel: group,onTap: () {
                  Get.to(Groupchatpage(groupChatModel: group));
                },);
              } else {
                return const SizedBox.shrink();
              }
          } else if (index == contacts.length + groups.length + 2) {
            return _buildSectionHeader("Gợi ý kết bạn (${suggestionContact.length})", context);
          } else {
            final suggestion = suggestionContact[index - contacts.length - groups.length - 3];
            return Listtilecontact( type: 2,user: suggestion, onTap: () {
                  chatController.navigateToChat(suggestion);
                },);
          }
        },

        separatorBuilder: (context, index) {
          // Không vẽ divider dưới tiêu đề
          if (index == 0 ||
              index == contacts.length || 
              index == contacts.length +1  ||
              index == contacts.length + groups.length +1 ||
              index == contacts.length + groups.length + 2) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Divider(
              height: 0.5,
              thickness: 0.5,
              color: Theme.of(context).dividerColor.withOpacity(0.2),
            ),
          );
        },
      ),
    );
  });
  }

  Widget _buildSectionHeader(String title, BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelSmall!.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
        ),
      ),
    );
  }
}