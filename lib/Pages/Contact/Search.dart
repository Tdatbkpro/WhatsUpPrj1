import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Controller/DbController.dart';
import 'package:whats_up/Controller/ChatController.dart';
import 'package:whats_up/Controller/ContactController.dart';
import 'package:whats_up/Model/User.dart';
import 'package:whats_up/Model/GroupChatModel.dart';
import 'package:whats_up/Pages/Contact/Widgets/ContactPopup.dart';
import 'package:whats_up/Pages/Contact/Widgets/ListTileContact.dart';
import 'package:whats_up/Pages/Contact/Widgets/TabBarSearch.dart';
import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:whats_up/Pages/Group/GroupChatPage.dart';

class Search extends StatefulWidget {
  const Search({super.key});

  @override
  State<Search> createState() => _SearchState();
}

class _SearchState extends State<Search> with TickerProviderStateMixin {
  final FocusNode _nodeSearch = FocusNode();
  final TextEditingController _controller = TextEditingController();
  bool _showClearIcon = false;
  late TabController _tabController;
  String _searchQuery = "";

  OverlayEntry? _contactOverlay;
  late Dbcontroller _dbController;
  late ChatController _chatController;
  late ContactController _contactController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);

    // Khởi tạo controllers
    _dbController = Get.put(Dbcontroller());
    _chatController = Get.put(ChatController());
    _contactController = Get.put(ContactController());

    _controller.addListener(() {
      setState(() {
        _showClearIcon = _controller.text.isNotEmpty;
        _searchQuery = _controller.text;
      });
    });

    _nodeSearch.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _nodeSearch.dispose();
    _controller.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _showContactPopup(BuildContext context) {
    final overlay = Overlay.of(context);
    final width = MediaQuery.of(context).size.width;

    _contactOverlay = OverlayEntry(
      builder: (context) => Stack(
        children: [
          GestureDetector(
            onTap: _hidePopup,
            behavior: HitTestBehavior.translucent,
            child: Container(
              color: Colors.transparent,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          Positioned(
            top: 50,
            left: width / 2,
            right: 12,
            child: const ContactPopup(),
          ),
        ],
      ),
    );

    overlay.insert(_contactOverlay!);
  }

  void _hidePopup() {
    _contactOverlay?.remove();
    _contactOverlay = null;
  }

  // Lấy danh sách bạn bè đã filter
  List<User> _getFilteredFriends() {
    List<User> friends = _dbController.friendList;

    if (_searchQuery.isNotEmpty) {
      friends = friends.where((friend) {
        return friend.name?.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ==
                true ||
            friend.bio?.toLowerCase().contains(_searchQuery.toLowerCase()) ==
                true;
      }).toList();
    }

    return friends;
  }

  // Lấy danh sách nhóm đã filter
  List<GroupChatModel> _getFilteredGroups() {
    List<GroupChatModel> groups = _dbController.groupJoins;

    // Lọc nhóm mà user đang tham gia
    groups = groups.where((group) {
      return group.memberRoles?.keys.contains(
            FirebaseAuth.instance.currentUser!.uid,
          ) ==
          true;
    }).toList();

    if (_searchQuery.isNotEmpty) {
      groups = groups.where((group) {
        return group.name?.toLowerCase().contains(_searchQuery.toLowerCase()) ==
                true ||
            group.description?.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ==
                true;
      }).toList();
    }

    return groups;
  }

  // Lấy danh sách gợi ý đã filter
  List<User> _getFilteredSuggestions() {
    List<User> suggestions = _dbController.notFriendList;

    if (_searchQuery.isNotEmpty) {
      suggestions = suggestions.where((suggestion) {
        return suggestion.name?.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ==
                true ||
            suggestion.bio?.toLowerCase().contains(
                  _searchQuery.toLowerCase(),
                ) ==
                true;
      }).toList();
    }

    return suggestions;
  }

  // Widget cho tab Tất cả (gộp của 3 tab kia)
  Widget _buildAllTab() {
    return Obx(() {
      if (!_dbController.isLoading.value) {
        return Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
        );
      }

      final friends = _getFilteredFriends();
      final groups = _getFilteredGroups();
      final suggestions = _getFilteredSuggestions();

      final allItems =
          friends.isNotEmpty || groups.isNotEmpty || suggestions.isNotEmpty;

      if (!allItems) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off,
                size: 48,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              ),
              const SizedBox(height: 12),
              Text(
                _searchQuery.isEmpty
                    ? "Không có dữ liệu"
                    : "Không tìm thấy kết quả",
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        );
      }

      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        children: [
          // Phần bạn bè
          if (friends.isNotEmpty) ...[
            _buildSectionHeader("Bạn bè (${friends.length})"),
            ...friends.map((friend) {
              _chatController.markAsReceived(friend.id!);
              return Listtilecontact(
                type: 0,
                user: friend,
                onTap: () {
                  _chatController.navigateToChat(friend);
                },
              );
            }).toList(),
            const SizedBox(height: 16),
          ],

          // Phần nhóm
          if (groups.isNotEmpty) ...[
            _buildSectionHeader("Nhóm (${groups.length})"),
            ...groups.map((group) {
              return Listtilecontact(
                type: 1,
                groupChatModel: group,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => Groupchatpage(groupChatModel: group),
                    ),
                  );
                },
              );
            }).toList(),
            const SizedBox(height: 16),
          ],

          // Phần gợi ý
          if (suggestions.isNotEmpty) ...[
            _buildSectionHeader("Gợi ý kết bạn (${suggestions.length})"),
            ...suggestions.map((suggestion) {
              return Listtilecontact(
                type: 2,
                user: suggestion,
                onTap: () {
                  _chatController.navigateToChat(suggestion);
                },
              );
            }).toList(),
          ],
        ],
      );
    });
  }

  // Widget cho tab Bạn bè
  Widget _buildFriendsTab() {
    return Obx(() {
      if (!_dbController.isLoading.value) {
        return Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
        );
      }

      final friends = _getFilteredFriends();

      if (friends.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.people_outline,
                size: 48,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              ),
              const SizedBox(height: 12),
              Text(
                _searchQuery.isEmpty
                    ? "Chưa có bạn bè nào"
                    : "Không tìm thấy bạn bè",
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        );
      }

      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        itemCount: friends.length,
        itemBuilder: (context, index) {
          final friend = friends[index];
          _chatController.markAsReceived(friend.id!);

          return Listtilecontact(
            type: 0,
            user: friend,
            onTap: () {
              _chatController.navigateToChat(friend);
            },
          );
        },
        separatorBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Divider(
              height: 0.5,
              thickness: 0.5,
              color: Theme.of(context).dividerColor.withOpacity(0.2),
            ),
          );
        },
      );
    });
  }

  // Widget cho tab Nhóm
  Widget _buildGroupsTab() {
    return Obx(() {
      if (!_dbController.isLoading.value) {
        return Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
        );
      }

      final groups = _getFilteredGroups();

      if (groups.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.group_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              ),
              const SizedBox(height: 12),
              Text(
                _searchQuery.isEmpty
                    ? "Chưa tham gia nhóm nào"
                    : "Không tìm thấy nhóm",
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        );
      }

      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        itemCount: groups.length,
        itemBuilder: (context, index) {
          final group = groups[index];

          return Listtilecontact(
            type: 1,
            groupChatModel: group,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => Groupchatpage(groupChatModel: group),
                ),
              );
            },
          );
        },
        separatorBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Divider(
              height: 0.5,
              thickness: 0.5,
              color: Theme.of(context).dividerColor.withOpacity(0.2),
            ),
          );
        },
      );
    });
  }

  // Widget cho tab Gợi ý
  Widget _buildSuggestionsTab() {
    return Obx(() {
      if (!_dbController.isLoading.value) {
        return Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
        );
      }

      final suggestions = _getFilteredSuggestions();

      if (suggestions.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.person_add_outlined,
                size: 48,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              ),
              const SizedBox(height: 12),
              Text(
                _searchQuery.isEmpty
                    ? "Không có gợi ý nào"
                    : "Không tìm thấy gợi ý",
                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
            ],
          ),
        );
      }

      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        itemCount: suggestions.length,
        itemBuilder: (context, index) {
          final suggestion = suggestions[index];

          return Listtilecontact(
            type: 2,
            user: suggestion,
            onTap: () {
              _chatController.navigateToChat(suggestion);
            },
          );
        },
        separatorBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Divider(
              height: 0.5,
              thickness: 0.5,
              color: Theme.of(context).dividerColor.withOpacity(0.2),
            ),
          );
        },
      );
    });
  }

  // Helper function để tạo section header
  Widget _buildSectionHeader(String title) {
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

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Danh bạ",
          style: Theme.of(
            context,
          ).textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w500),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.archive_outlined, size: 22),
            onPressed: () {},
          ),
          IconButton(
            icon: Icon(Icons.add_comment_outlined, size: 22),
            onPressed: () {
              if (_contactOverlay == null) {
                _showContactPopup(context);
              } else {
                _hidePopup();
              }
            },
          ),
        ],
        bottom: TabBarSearch(_tabController, context),
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: colorScheme.surfaceVariant,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.search,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      focusNode: _nodeSearch,
                      style: Theme.of(
                        context,
                      ).textTheme.bodySmall!.copyWith(fontSize: 14),
                      cursorColor: colorScheme.primary,
                      decoration: InputDecoration(
                        hintText: "Tìm kiếm...",
                        hintStyle: Theme.of(context).textTheme.bodySmall!
                            .copyWith(
                              color: colorScheme.onSurfaceVariant.withOpacity(
                                0.6,
                              ),
                              fontSize: 14,
                            ),
                        border: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 10,
                        ),
                        suffixIcon: _showClearIcon
                            ? IconButton(
                                icon: Icon(
                                  Icons.close,
                                  size: 18,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                onPressed: () {
                                  _controller.clear();
                                  FocusScope.of(context).unfocus();
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // TabBarView với 4 tab
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Tab 1: Tất cả (gộp của 3 tab dưới)
                _buildAllTab(),

                // Tab 2: Bạn bè
                _buildFriendsTab(),

                // Tab 3: Nhóm
                _buildGroupsTab(),

                // Tab 4: Gợi ý kết bạn
                _buildSuggestionsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
