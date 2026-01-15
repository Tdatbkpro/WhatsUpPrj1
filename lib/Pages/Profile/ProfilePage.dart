// lib/Pages/Profile/ProfilePage.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Controller/ProfileController.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Pages/Profile/Widget/UserProfile.dart';

class Profilepage extends StatelessWidget {
  final User userInfo;
  const Profilepage({super.key, required this.userInfo});

  @override
  Widget build(BuildContext context) {
    Profilecontroller profilecontroller = Get.put(Profilecontroller());

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        title: Text(
          "Hồ sơ",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Theme.of(context).colorScheme.onBackground,
        actions: [
          if (userInfo.id == profilecontroller.currentUser.value.id) ... [
            IconButton(
              onPressed: () {
                Get.toNamed("/updateProfilePath");
              },
              icon: Icon(Icons.edit_rounded, size: 22),
              tooltip: "Chỉnh sửa hồ sơ",
            )
          ]
        ],
      ),
      body: SafeArea(
        child: Userprofile(userInfo: userInfo)
      ),
    );
  }
}