import 'package:flutter/material.dart';

PreferredSizeWidget TabBarSearch(TabController controller, BuildContext context) {
  return PreferredSize(
    preferredSize: const Size.fromHeight(40),
    child: Container(
      alignment: Alignment.center,
      child: TabBar(
        dividerHeight: 0,
        indicatorWeight: 2.0,
        controller: controller,
        tabs: const [
          Tab(text: "Tất cả"),
          Tab(text: "Bạn bè"),
          Tab(text: "Nhóm"),
          Tab(text: "Gợi ý"),
        ],
        labelStyle: Theme.of(context).textTheme.labelSmall!.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        unselectedLabelStyle: Theme.of(context).textTheme.labelSmall!.copyWith(
          fontSize: 12,
        ),
        splashBorderRadius: BorderRadius.circular(8),
        indicatorColor: Theme.of(context).colorScheme.primary,
        labelColor: Theme.of(context).colorScheme.primary,
        unselectedLabelColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
        dividerColor: Colors.transparent,
      ),
    ),
  );
}