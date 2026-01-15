// MyTabBar.dart - Phiên bản hiện đại
import 'package:flutter/material.dart';

PreferredSizeWidget MyTabBar(TabController controller, BuildContext context) {
  return TabBar(
    controller: controller,
    tabs: const [
      Tab(
        icon: Icon(Icons.chat_bubble_outline, size: 20),
        text: "Chats",
      ),
      Tab(
        icon: Icon(Icons.group_outlined, size: 20),
        text: "Groups",
      ),
      Tab(
        icon: Icon(Icons.call_outlined, size: 20),
        text: "Calls",
      ),
    ],
    labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 12,
    ),
    unselectedLabelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
      fontSize: 12,
    ),
    indicator: BoxDecoration(
      gradient: LinearGradient(
        colors: [
          Theme.of(context).colorScheme.primary,
          Theme.of(context).colorScheme.primary.withOpacity(0.8),
        ],
      ),
      borderRadius: BorderRadius.circular(12),
    ),
    indicatorSize: TabBarIndicatorSize.tab,
    indicatorPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    labelColor: Colors.white,
    unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
    splashBorderRadius: BorderRadius.circular(12),
    dividerColor: Colors.transparent,
    overlayColor: MaterialStateProperty.all(
      Theme.of(context).colorScheme.primary.withOpacity(0.1),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 16),
  );
}