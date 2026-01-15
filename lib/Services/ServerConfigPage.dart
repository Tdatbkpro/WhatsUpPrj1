// ServerConfigPage.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whats_up/Services/NetworkService.dart';

class ServerConfigPage extends StatefulWidget {
  final Function(bool)? onConfigChanged;
  
  const ServerConfigPage({super.key, this.onConfigChanged});

  @override
  State<ServerConfigPage> createState() => _ServerConfigPageState();
}

class _ServerConfigPageState extends State<ServerConfigPage> {
  final TextEditingController _urlController = TextEditingController();
  bool _isTesting = false;
  bool _isConnected = false;
  String _testResult = '';
  bool _showAdvanced = false;

  @override
  void initState() {
    super.initState();
    _loadSavedUrl();
  }

  Future<void> _loadSavedUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('server_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _urlController.text = savedUrl;
      setState(() {
        _isConnected = true;
      });
    }
  }

  Future<void> _testConnection() async {
    final url = _urlController.text.trim();
    
    if (url.isEmpty) {
      setState(() {
        _testResult = '⚠️ Vui lòng nhập URL server';
      });
      return;
    }

    setState(() {
      _isTesting = true;
      _testResult = '🔄 Đang kiểm tra kết nối...';
    });

    try {
      final isValid = await NetworkService.checkConnection(url);
      
      if (isValid) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('server_url', url);
        
        setState(() {
          _isConnected = true;
          _testResult = '✅ Kết nối thành công!';
        });
        
        widget.onConfigChanged?.call(true);
        
        // Quay lại màn hình trước sau 1.5 giây
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) {
            Get.back();
          }
        });
        
      } else {
        setState(() {
          _isConnected = false;
          _testResult = '❌ Không thể kết nối đến server';
        });
      }
    } catch (e) {
      setState(() {
        _isConnected = false;
        _testResult = '🔥 Lỗi: ${e.toString()}';
      });
    } finally {
      setState(() {
        _isTesting = false;
      });
    }
  }

  Future<void> _clearConfig() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('server_url');
    
    setState(() {
      _urlController.clear();
      _isConnected = false;
      _testResult = '🗑️ Đã xóa cấu hình server';
    });
  }

  void _useSampleUrl(String url) {
    setState(() {
      _urlController.text = url;
      _testResult = '📋 Đã sao chép URL mẫu';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Get.theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header với nút back
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Get.back(),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Cấu hình Server',
                    style: Get.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 20),
              
              // Card chính
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // URL Input
                      _buildUrlInput(),
                      
                      const SizedBox(height: 20),
                      
                      // Test Button
                      _buildTestButton(),
                      
                      const SizedBox(height: 20),
                      
                      // Test Result
                      if (_testResult.isNotEmpty) _buildTestResult(),
                    ],
                  ),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Quick Actions Card
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: _buildQuickActions(),
                ),
              ),
              
              const SizedBox(height: 20),
              
              // Advanced Options
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: _buildAdvancedSection(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUrlInput() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Server URL',
          style: Get.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _urlController,
          decoration: InputDecoration(
            hintText: 'https://your-server.com',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            prefixIcon: Icon(
              Icons.link,
              color: _isConnected ? Colors.green : Get.theme.primaryColor,
            ),
            filled: true,
            fillColor: Get.theme.cardColor,
          ),
          style: Get.textTheme.bodyLarge,
        ),
      ],
    );
  }

  Widget _buildTestButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _isTesting ? null : _testConnection,
        style: ElevatedButton.styleFrom(
          backgroundColor: _isConnected ? Colors.green : Get.theme.primaryColor,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 3,
        ),
        icon: _isTesting
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(
                _isConnected ? Icons.check_circle : Icons.wifi_find,
                size: 22,
              ),
        label: Text(
          _isTesting 
              ? 'Đang kiểm tra...'
              : _isConnected 
                  ? 'Đã kết nối'
                  : 'Kiểm tra kết nối',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTestResult() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _testResult.contains('✅') || _testResult.contains('🔄')
            ? Colors.green.withOpacity(0.1)
            : Colors.red.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _testResult.contains('✅') || _testResult.contains('🔄')
              ? Colors.green.withOpacity(0.3)
              : Colors.red.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            _testResult.contains('✅') ? Icons.check_circle :
            _testResult.contains('🔄') ? Icons.refresh :
            Icons.error,
            color: _testResult.contains('✅') ? Colors.green :
                   _testResult.contains('🔄') ? Colors.blue : Colors.red,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              _testResult,
              style: Get.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'URL mẫu nhanh',
          style: Get.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _buildSampleChip('Supabase', 'https://project.supabase.co'),
            _buildSampleChip('Localhost', 'http://10.0.2.2:3000'),
            _buildSampleChip('Heroku', 'https://your-app.herokuapp.com'),
            _buildSampleChip('Render', 'https://your-app.onrender.com'),
          ],
        ),
      ],
    );
  }

  Widget _buildSampleChip(String label, String url) {
    return ActionChip(
      avatar: const Icon(Icons.content_copy, size: 16),
      label: Text(label),
      onPressed: () => _useSampleUrl(url),
      backgroundColor: Get.theme.cardColor,
      side: BorderSide(color: Get.theme.dividerColor),
    );
  }

  Widget _buildAdvancedSection() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Tùy chọn nâng cao',
                style: Get.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                _showAdvanced ? Icons.expand_less : Icons.expand_more,
              ),
              onPressed: () {
                setState(() {
                  _showAdvanced = !_showAdvanced;
                });
              },
            ),
          ],
        ),
        
        if (_showAdvanced) ...[
          const SizedBox(height: 16),
          ListTile(
            leading: Icon(Icons.delete_outline, color: Colors.red),
            title: Text('Xóa cấu hình'),
            subtitle: Text('Xóa URL server đã lưu'),
            trailing: ElevatedButton(
              onPressed: _clearConfig,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.withOpacity(0.1),
                foregroundColor: Colors.red,
              ),
              child: const Text('Xóa'),
            ),
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }
}