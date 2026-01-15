// Homepage.dart - Logo và appName cùng hàng
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:whats_up/Config/Images.dart';
import 'package:whats_up/Config/Strings.dart';
import 'package:whats_up/Controller/AuthController.dart';
import 'package:whats_up/Controller/CallController.dart';
import 'package:whats_up/Controller/ChatController.dart';
import 'package:whats_up/Controller/ProfileController.dart';
import 'package:whats_up/Pages/HomePage/Widget/CallList.dart';
import 'package:whats_up/Pages/HomePage/Widget/ChatList.dart';
import 'package:whats_up/Pages/HomePage/Widget/GroupChatList.dart';
import 'package:whats_up/Pages/HomePage/Widget/MyTabBar.dart';
import 'package:whats_up/Pages/Notifi/NotificationPage.dart';
import 'package:whats_up/Pages/Profile/ProfilePage.dart';

class Homepage extends StatefulWidget {
  const Homepage({super.key});

  @override
  State<Homepage> createState() => _HomepageState();
}

class _HomepageState extends State<Homepage> with TickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  Authcontroller authcontroller = Get.put(Authcontroller());
  final ChatController chatController = Get.put(ChatController());
  CallController callController = Get.put(CallController());
  
  @override
  void initState() {
    super.initState();
    chatController.markAsReceived(FirebaseAuth.instance.currentUser!.uid);
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _getBackgroundColor(context),
      body: Column(
        children: [
          _buildAppBar(context),
          _buildTabBar(),
          Expanded(child: _buildBody()),
        ],
      ),
      floatingActionButton: _buildFloatingActionButton(context),
    );
  }

  Color _getBackgroundColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.grey[900]!
        : Colors.grey[50]!;
  }

  Widget _buildFloatingActionButton(BuildContext context) {
    return FloatingActionButton(
      onPressed: () {
        Get.toNamed("contact");
      },
      backgroundColor: Theme.of(context).colorScheme.primary,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              Theme.of(context).colorScheme.primary,
              Theme.of(context).colorScheme.primary.withOpacity(0.8),
            ],
          ),
        ),
        child: const Icon(Icons.chat, color: Colors.white, size: 24),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _getAppBarColor(context),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Logo và tên app - CÙNG HÀNG
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: SvgPicture.asset(
                        AssetImages.appIconSVG,
                        width: 24,
                        height: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    WelcomeString.appName,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 20,
                    ),
                  ),
                ],
              ),
              
              const Spacer(),
              
              // Actions
              ..._buildAppBarActions(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: _getAppBarColor(context),
      child: MyTabBar(_tabController, context),
    );
  }

  List<Widget> _buildAppBarActions() {
    return [
      _buildAppBarAction(
        icon: Icons.notifications_outlined,
        onPressed: () => Get.to(() => NotificationScreen()),
      ),
      _buildAppBarAction(
        icon: Icons.search,
        onPressed: () => Get.toNamed("contact"),
      ),
      _buildAppBarAction(
        icon: Icons.more_vert,
        onPressed: () => Get.toNamed("/updateProfilePath"),
      ),
    ];
  }

  Widget _buildAppBarAction({required IconData icon, required VoidCallback onPressed}) {
    return Container(
      margin: const EdgeInsets.only(left: 4),
      child: IconButton(
        icon: Icon(icon, size: 24),
        onPressed: onPressed,
        style: IconButton.styleFrom(
          shape: const CircleBorder(),
          backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
          padding: const EdgeInsets.all(8),
        ),
      ),
    );
  }

  Color _getAppBarColor(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.grey[900]!
        : Colors.white;
  }

  Widget _buildBody() {
    return Container(
      decoration: BoxDecoration(
        gradient: _getBodyGradient(context),
      ),
      child: TabBarView(
        controller: _tabController,
        children: const [
          Chatlist(),
          Groupchatlist(),
          CallList() // Thay bằng CallList khi có component
        ],
      ),
    );
  }

  LinearGradient _getBodyGradient(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.grey[900]!,
              Colors.black87,
            ],
          )
        : LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              Colors.grey[50]!,
            ],
          );
  }
}