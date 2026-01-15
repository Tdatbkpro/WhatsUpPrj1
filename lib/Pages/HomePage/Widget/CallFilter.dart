import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CallFilterPage extends StatefulWidget {
  final String currentFilter;
  final String currentCallType;
  
  const CallFilterPage({
    Key? key,
    required this.currentFilter,
    required this.currentCallType,
  }) : super(key: key);

  @override
  State<CallFilterPage> createState() => _CallFilterPageState();
}

class _CallFilterPageState extends State<CallFilterPage> {
  late String _selectedFilter;
  late String _selectedCallType;
  late String _selectedTime;
  late String _selectedStatus;
  
  @override
  void initState() {
    super.initState();
    _selectedFilter = widget.currentFilter;
    _selectedCallType = widget.currentCallType;
    _selectedTime = 'all';
    _selectedStatus = 'all';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Lọc cuộc gọi',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _selectedFilter = 'all';
                _selectedCallType = 'all';
                _selectedTime = 'all';
                _selectedStatus = 'all';
              });
            },
            child: const Text(
              'Đặt lại',
              style: TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          // Section 1: Trạng thái cuộc gọi
          _buildSection(
            title: 'Trạng thái cuộc gọi',
            children: [
              _buildOptionTile(
                label: 'Tất cả',
                value: 'all',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
              _buildOptionTile(
                label: 'Thành công',
                value: 'accepted',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
              _buildOptionTile(
                label: 'Đã từ chối',
                value: 'declined',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
              _buildOptionTile(
                label: 'Cuộc gọi nhỡ',
                value: 'missed',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
              _buildOptionTile(
                label: 'Đã hủy',
                value: 'cancelled',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
              _buildOptionTile(
                label: 'Đã kết thúc',
                value: 'ended',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
              _buildOptionTile(
                label: 'Không trả lời',
                value: 'timeout',
                selectedValue: _selectedStatus,
                onSelected: (value) => setState(() => _selectedStatus = value),
              ),
            ],
          ),

          // Section 2: Loại cuộc gọi
          _buildSection(
            title: 'Loại cuộc gọi',
            children: [
              _buildOptionTile(
                label: 'Tất cả',
                value: 'all',
                selectedValue: _selectedCallType,
                onSelected: (value) => setState(() => _selectedCallType = value),
              ),
              _buildOptionTile(
                label: 'Gọi thoại',
                value: 'audio',
                selectedValue: _selectedCallType,
                onSelected: (value) => setState(() => _selectedCallType = value),
              ),
              _buildOptionTile(
                label: 'Gọi video',
                value: 'video',
                selectedValue: _selectedCallType,
                onSelected: (value) => setState(() => _selectedCallType = value),
              ),
            ],
          ),

          // Section 3: Khoảng thời gian
          _buildSection(
            title: 'Khoảng thời gian',
            children: [
              _buildOptionTile(
                label: 'Tất cả thời gian',
                value: 'all',
                selectedValue: _selectedTime,
                onSelected: (value) => setState(() => _selectedTime = value),
              ),
              _buildOptionTile(
                label: 'Hôm nay',
                value: 'today',
                selectedValue: _selectedTime,
                onSelected: (value) => setState(() => _selectedTime = value),
              ),
              _buildOptionTile(
                label: 'Hôm qua',
                value: 'yesterday',
                selectedValue: _selectedTime,
                onSelected: (value) => setState(() => _selectedTime = value),
              ),
              _buildOptionTile(
                label: '7 ngày qua',
                value: '7days',
                selectedValue: _selectedTime,
                onSelected: (value) => setState(() => _selectedTime = value),
              ),
              _buildOptionTile(
                label: '30 ngày qua',
                value: '30days',
                selectedValue: _selectedTime,
                onSelected: (value) => setState(() => _selectedTime = value),
              ),
            ],
          ),

          // Section 4: Hướng cuộc gọi
          _buildSection(
            title: 'Hướng cuộc gọi',
            children: [
              _buildOptionTile(
                label: 'Tất cả',
                value: 'all',
                selectedValue: _selectedFilter,
                onSelected: (value) => setState(() => _selectedFilter = value),
              ),
              _buildOptionTile(
                label: 'Gọi đi',
                value: 'outgoing',
                selectedValue: _selectedFilter,
                onSelected: (value) => setState(() => _selectedFilter = value),
              ),
              _buildOptionTile(
                label: 'Gọi đến',
                value: 'incoming',
                selectedValue: _selectedFilter,
                onSelected: (value) => setState(() => _selectedFilter = value),
              ),
              _buildOptionTile(
                label: 'Cuộc gọi nhỡ',
                value: 'missed',
                selectedValue: _selectedFilter,
                onSelected: (value) => setState(() => _selectedFilter = value),
              ),
            ],
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey[300]!)),
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Get.back(),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: BorderSide(color: Colors.grey[400]!),
                ),
                child: const Text(
                  'Hủy',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  Get.back(result: {
                    'filter': _selectedFilter,
                    'callType': _selectedCallType,
                    'timeFilter': _selectedTime,
                    'statusFilter': _selectedStatus,
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Áp dụng',
                  style: TextStyle(fontSize: 14, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildOptionTile({
    required String label,
    required String value,
    required String selectedValue,
    required ValueChanged<String> onSelected,
  }) {
    final isSelected = selectedValue == value;
    
    return GestureDetector(
      onTap: () => onSelected(value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).colorScheme.primary.withOpacity(0.1)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey[700],
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
          ],
        ),
      ),
    );
  }
}