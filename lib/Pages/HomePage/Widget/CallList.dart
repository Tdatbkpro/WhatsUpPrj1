import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:whats_up/Controller/CallController.dart';
import 'package:whats_up/Model/CallModel.dart';
import 'package:whats_up/Pages/HomePage/Widget/CallFilter.dart';
import 'package:whats_up/Pages/HomePage/Widget/CallTile.dart';

class CallList extends StatefulWidget {
  const CallList({Key? key}) : super(key: key);

  @override
  State<CallList> createState() => _CallListState();
}

class _CallListState extends State<CallList> {
  final CallController callController = Get.find<CallController>();
  final FirebaseAuth auth = FirebaseAuth.instance;
  final ScrollController _scrollController = ScrollController();
  
  String _filterType = 'all'; // 'all', 'missed', 'outgoing', 'incoming'
  String _callType = 'all'; // 'all', 'audio', 'video'
  String _timeFilter = 'all'; // 'all', 'today', 'yesterday', '7days', '30days'
  String _statusFilter = 'all'; // 'all', 'accepted', 'declined', 'missed', 'cancelled', 'ended', 'timeout'
  
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Có thể thêm load more ở đây nếu cần
  }

  // Lọc và nhóm cuộc gọi theo ngày
  Map<String, List<CallModel>> _groupCallsByDate(List<CallModel> calls) {
    final Map<String, List<CallModel>> grouped = {};
    
    // Lọc theo các điều kiện
    List<CallModel> filteredCalls = calls.where((call) {
      // Lọc theo loại cuộc gọi (audio/video)
      if (_callType != 'all' && call.type != _callType) {
        return false;
      }
      
      // Lọc theo trạng thái cuộc gọi
      if (_statusFilter != 'all' && call.status != _statusFilter) {
        return false;
      }
      
      // Lọc theo hướng cuộc gọi (gọi đi/gọi đến)
      if (_filterType != 'all') {
        if (_filterType == 'outgoing') {
          if (call.callerUid != auth.currentUser?.uid) return false;
        } else if (_filterType == 'incoming') {
          if (call.receiverUid != auth.currentUser?.uid) return false;
        } else if (_filterType == 'missed') {
          if (call.receiverUid != auth.currentUser?.uid) return false;
          if (call.status != 'missed' && call.status != 'declined' && call.status != 'timeout') return false;
        }
      }
      
      // Lọc theo thời gian
      if (_timeFilter != 'all' && call.createdAt != null) {
        final callDate = call.createdAt!.toDate();
        final now = DateTime.now();
        
        switch (_timeFilter) {
          case 'today':
            final today = DateTime(now.year, now.month, now.day);
            final callDay = DateTime(callDate.year, callDate.month, callDate.day);
            if (callDay != today) return false;
            break;
          case 'yesterday':
            final yesterday = DateTime(now.year, now.month, now.day - 1);
            final callDay = DateTime(callDate.year, callDate.month, callDate.day);
            if (callDay != yesterday) return false;
            break;
          case '7days':
            final weekAgo = now.subtract(const Duration(days: 7));
            if (callDate.isBefore(weekAgo)) return false;
            break;
          case '30days':
            final monthAgo = now.subtract(const Duration(days: 30));
            if (callDate.isBefore(monthAgo)) return false;
            break;
        }
      }
      
      return true;
    }).toList();
    
    // Sắp xếp theo thời gian mới nhất
    filteredCalls.sort((a, b) {
      final aTime = a.createdAt ?? Timestamp.now();
      final bTime = b.createdAt ?? Timestamp.now();
      return bTime.compareTo(aTime);
    });
    
    // Nhóm theo ngày
    for (final call in filteredCalls) {
      if (call.createdAt == null) continue;
      
      final date = call.createdAt!.toDate();
      final dateKey = DateFormat('dd/MM/yyyy').format(date);
      
      if (!grouped.containsKey(dateKey)) {
        grouped[dateKey] = [];
      }
      grouped[dateKey]!.add(call);
    }
    
    return grouped;
  }

  // Tính tổng số cuộc gọi nhỡ
  int _getMissedCallCount(List<CallModel> calls) {
    return calls.where((call) {
      return call.receiverUid == auth.currentUser?.uid &&
             (call.status == 'missed' || 
              call.status == 'declined' ||
              call.status == 'timeout');
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    final userId = auth.currentUser?.uid;
    
    return Scaffold(
      backgroundColor: const Color(0xFF121212), // Nền tối
      body: Column(
        children: [
          // Filter bar
          _buildFilterBar(),
          
          // Statistics
          _buildStatistics(),
          
          // Call list
          Expanded(
            child: RefreshIndicator(
              color: Theme.of(context).colorScheme.primary,
              backgroundColor: const Color(0xFF1A1A1A),
              onRefresh: () async {
                setState(() {});
              },
              child: StreamBuilder<List<CallModel>>(
                stream: callController.getCallHistory(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _buildLoadingState();
                  }

                  if (snapshot.hasError) {
                    return _buildErrorState(snapshot.error.toString());
                  }

                  final calls = snapshot.data ?? [];
                  
                  if (calls.isEmpty) {
                    return _buildEmptyState();
                  }
                  
                  return _buildCallList(calls);
                },
              ),
            ),
          ),
        ],
      ),
      
      // Floating action button để gọi mới
      floatingActionButton: Container(
        margin: const EdgeInsets.only(bottom: 80),
        child: FloatingActionButton(
          heroTag: 'call_fab',
          onPressed: () {
            Get.toNamed("contact", arguments: {'fromCall': true});
          },
          backgroundColor: Colors.white, // Nền trắng cho button
          elevation: 4,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.white, // Nền trắng
            ),
            child: Icon(
              Icons.add_call, 
              color: Theme.of(context).colorScheme.primary, // Màu chữ primary
              size: 22,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      color: const Color(0xFF1A1A1A), // Nền tối hơn
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('Tất cả', 'all'),
                  const SizedBox(width: 6),
                  _buildFilterChip('Gọi nhỡ', 'missed'),
                  const SizedBox(width: 6),
                  _buildFilterChip('Gọi đi', 'outgoing'),
                  const SizedBox(width: 6),
                  _buildFilterChip('Gọi đến', 'incoming'),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.filter_list, size: 22, color: Colors.white),
            onPressed: () async {
              final result = await Get.to(() => CallFilterPage(
                currentFilter: _filterType,
                currentCallType: _callType,
              ));
              
              if (result != null) {
                setState(() {
                  _filterType = result['filter'] ?? 'all';
                  _callType = result['callType'] ?? 'all';
                  _timeFilter = result['timeFilter'] ?? 'all';
                  _statusFilter = result['statusFilter'] ?? 'all';
                });
              }
            },
            tooltip: 'Lọc nâng cao',
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filterType == value;
    
    return ChoiceChip(
      label: Text(
        label, 
        style: TextStyle(
          fontSize: 12,
          color: isSelected ? Colors.black : Colors.white, // Chữ tối khi selected, sáng khi không
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _filterType = selected ? value : 'all';
        });
      },
      backgroundColor: Colors.grey[800], // Nền tối khi không selected
      selectedColor: Colors.white, // Nền trắng khi selected
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSelected
              ? Colors.white
              : Colors.grey[700]!,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    );
  }

  Widget _buildStatistics() {
    return StreamBuilder<List<CallModel>>(
      stream: callController.getCallHistory(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox();
        
        final calls = snapshot.data ?? [];
        final missedCount = _getMissedCallCount(calls);
        final totalCount = calls.length;
        final todayCalls = calls.where((call) {
          if (call.createdAt == null) return false;
          final date = call.createdAt!.toDate();
          final now = DateTime.now();
          return date.year == now.year &&
                 date.month == now.month &&
                 date.day == now.day;
        }).length;
        
        return Container(
          color: const Color(0xFF1A1A1A),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildStatItem(
                value: totalCount.toString(),
                label: 'Tổng',
                color: Colors.blue,
              ),
              _buildStatItem(
                value: missedCount.toString(),
                label: 'Nhỡ',
                color: Colors.red,
              ),
              _buildStatItem(
                value: todayCalls.toString(),
                label: 'Hôm nay',
                color: Colors.green,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStatItem({
    required String value,
    required String label,
    required Color color,
  }) {
    return Column(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withOpacity(0.1),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Center(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return ListView.builder(
      itemCount: 8,
      physics: const AlwaysScrollableScrollPhysics(),
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: Colors.grey,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.grey[700],
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: 100,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.grey[800],
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildErrorState(String error) {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline,
                size: 40,
                color: Colors.red,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Không thể tải lịch sử",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Đã xảy ra lỗi khi tải lịch sử cuộc gọi",
              style: TextStyle(
                fontSize: 14,
                color: Colors.white70,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => setState(() {}),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white, // Nền trắng cho button
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
              child: Text(
                "Thử lại",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary, // Chữ primary
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.6,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.call,
                size: 40,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "Chưa có cuộc gọi nào",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "Bắt đầu cuộc trò chuyện với bạn bè\nvà người thân bằng cuộc gọi",
              style: TextStyle(
                fontSize: 14,
                color: Colors.white70,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Get.toNamed("contact", arguments: {'fromCall': true}),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white, // Nền trắng cho button
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_call, 
                    size: 18, 
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "Bắt đầu cuộc gọi",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCallList(List<CallModel> calls) {
    final groupedCalls = _groupCallsByDate(calls);
    
    if (groupedCalls.isEmpty) {
      return _buildEmptyState();
    }
    
    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: groupedCalls.length * 2, // *2 vì có header và items
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemBuilder: (context, index) {
        if (index.isOdd) {
          // Items
          final groupIndex = index ~/ 2;
          final dateKey = groupedCalls.keys.elementAt(groupIndex);
          final groupCalls = groupedCalls[dateKey]!;
          
          return Column(
            children: groupCalls.map((call) {
              return CallTile(
                call: call,
                currentUserId: auth.currentUser?.uid ?? '',
                onTap: () {
                  _showCallDetails(call);
                },
              );
            }).toList(),
          );
        } else {
          // Header
          final groupIndex = index ~/ 2;
          final dateKey = groupedCalls.keys.elementAt(groupIndex);
          
          return _buildDateHeader(dateKey, groupedCalls[dateKey]!.length);
        }
      },
    );
  }

  Widget _buildDateHeader(String dateKey, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _formatDateHeader(dateKey),
              style: const TextStyle(
                fontSize: 12,
                color: Colors.white70,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '$count cuộc gọi',
              style: const TextStyle(
                fontSize: 11,
                color: Colors.white70,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateHeader(String dateKey) {
    try {
      final date = DateFormat('dd/MM/yyyy').parse(dateKey);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final yesterday = today.subtract(const Duration(days: 1));
      final dateDay = DateTime(date.year, date.month, date.day);
      
      if (dateDay == today) {
        return 'Hôm nay';
      } else if (dateDay == yesterday) {
        return 'Hôm qua';
      } else if (now.difference(date).inDays < 7) {
        return DateFormat('EEEE', 'vi_VN').format(date);
      } else {
        return dateKey;
      }
    } catch (e) {
      return dateKey;
    }
  }

  void _showCallDetails(CallModel call) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return CallDetailsSheet(call: call);
      },
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}

// Sheet hiển thị chi tiết cuộc gọi
class CallDetailsSheet extends StatelessWidget {
  final CallModel call;
  
  const CallDetailsSheet({Key? key, required this.call}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isOutgoing = call.callerUid == FirebaseAuth.instance.currentUser?.uid;
    final otherName = isOutgoing ? call.receiverName : call.callerName;
    final otherPic = isOutgoing ? call.receiverPic : call.callerPic;
    
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Center(
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.grey[800],
                    backgroundImage: otherPic != null ? NetworkImage(otherPic) : null,
                    child: otherPic == null
                        ? Text(
                            otherName?[0].toUpperCase() ?? '?',
                            style: const TextStyle(
                              fontSize: 20,
                              color: Colors.white,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    otherName ?? 'Người dùng',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _getCallTypeText(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 20),
            
            // Thông tin chi tiết
            _buildDetailItem(
              icon: Icons.phone,
              title: 'Loại cuộc gọi',
              value: call.type == 'video' ? 'Video call' : 'Audio call',
            ),
            
            _buildDetailItem(
              icon: isOutgoing ? Icons.call_made : Icons.call_received,
              title: 'Hướng cuộc gọi',
              value: isOutgoing ? 'Gọi đi' : 'Gọi đến',
            ),
            
            _buildDetailItem(
              icon: _getStatusIcon(),
              title: 'Trạng thái',
              value: _getStatusText(),
              valueColor: _getStatusColor(),
            ),
            
            if (call.meetingId != null)
              _buildDetailItem(
                icon: Icons.video_call,
                title: 'Meeting ID',
                value: call.meetingId!,
              ),
            
            _buildDetailItem(
              icon: Icons.access_time,
              title: 'Thời gian',
              value: _formatTime(),
            ),
            
            const SizedBox(height: 20),
            
            // Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      // TODO: Implement redial
                      Get.back();
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      side: BorderSide(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          call.type == 'video' ? Icons.videocam : Icons.call, 
                          size: 18, 
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Gọi lại',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // TODO: Implement message
                      Get.back();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white, // Nền trắng
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat, 
                          size: 18, 
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Nhắn tin',
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailItem({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white.withOpacity(0.6)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: valueColor ?? Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getCallTypeText() {
    final isOutgoing = call.callerUid == FirebaseAuth.instance.currentUser?.uid;
    final type = call.type == 'video' ? 'video' : 'thoại';
    return isOutgoing ? 'Bạn đã gọi ${type}' : 'Bạn đã nhận cuộc gọi ${type}';
  }

  IconData _getStatusIcon() {
    switch (call.status?.toLowerCase()) {
      case 'accepted':
        return Icons.check_circle;
      case 'declined':
      case 'missed':
        return Icons.call_missed;
      case 'timeout':
        return Icons.timer_off;
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.call;
    }
  }

  String _getStatusText() {
    switch (call.status?.toLowerCase()) {
      case 'accepted':
        return 'Thành công';
      case 'declined':
        return 'Đã từ chối';
      case 'missed':
        return 'Cuộc gọi nhỡ';
      case 'timeout':
        return 'Không trả lời';
      case 'cancelled':
        return 'Đã hủy';
      case 'ringing':
      case 'dialing':
        return 'Đang thực hiện';
      default:
        return 'Không xác định';
    }
  }

  Color _getStatusColor() {
    switch (call.status?.toLowerCase()) {
      case 'accepted':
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
        return Colors.white;
    }
  }

  String _formatTime() {
    if (call.createdAt == null) return 'Không xác định';
    
    try {
      final date = call.createdAt!.toDate();
      return DateFormat('HH:mm dd/MM/yyyy').format(date);
    } catch (e) {
      return 'Không xác định';
    }
  }
}