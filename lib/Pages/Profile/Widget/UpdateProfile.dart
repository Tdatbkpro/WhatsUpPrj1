import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Animation/lottie_animation.dart';
import 'package:whats_up/Config/Images.dart';
import 'package:whats_up/Controller/AuthController.dart';
import 'package:whats_up/Controller/ImagePickerController.dart';
import 'package:whats_up/Controller/ProfileController.dart';
import 'package:whats_up/Model/User.dart';

class Updateprofile extends StatefulWidget {
  const Updateprofile({super.key});

  @override
  State<Updateprofile> createState() => _UpdateprofileState();
}

class _UpdateprofileState extends State<Updateprofile> {
  final FocusNode _nodeName = FocusNode();
  final FocusNode _nodePhone = FocusNode();
  final FocusNode _nodeBio = FocusNode();

  final emailController = TextEditingController();
  final nameController = TextEditingController();
  final phoneController = TextEditingController();
  final bioController = TextEditingController();
  
  final ImagePickerController imagePickerController = Get.put(ImagePickerController());
  final Profilecontroller profilecontroller = Get.put(Profilecontroller());
  final Authcontroller authcontroller = Get.put(Authcontroller());

  final RxBool _isEdit = false.obs;
  final RxString _imagePath = "".obs;
  final RxBool _isLoading = false.obs;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  void _loadUserData() async {
    await profilecontroller.getUserProfileDetail();
    final User currentUser = profilecontroller.currentUser.value;
    nameController.text = currentUser.name ?? '';
    phoneController.text = currentUser.phoneNumber ?? '';
    bioController.text = currentUser.bio ?? '';
    emailController.text = currentUser.email ?? '';
  }

  @override
Widget build(BuildContext context) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  
  return Scaffold(
    backgroundColor: Theme.of(context).colorScheme.background,
    appBar: AppBar(
      title: Text(
        "Chỉnh sửa hồ sơ",
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 16,
        ),
      ),
      centerTitle: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      foregroundColor: Theme.of(context).colorScheme.onBackground,
      actions: [
        // Sửa logic hiển thị nút đăng xuất
        Obx(() => !_isEdit.value 
          ? IconButton(
              onPressed: () => _showLogoutDialog(context),
              icon: Icon(Icons.logout_rounded, size: 22),
              tooltip: "Đăng xuất",
            )
          : Container(),
        )
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          // Header với ảnh đại diện
          Container(
            padding: EdgeInsets.symmetric(vertical: 20, horizontal: 20),
            decoration: BoxDecoration(
              color: isDark 
                ? Theme.of(context).colorScheme.surface.withOpacity(0.6)
                : Colors.white,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 12,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    Container(
                      padding: EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                      ),
                      child: Obx(() {
                        if (_imagePath.value.isNotEmpty) {
                          return CircleAvatar(
                            radius: 50,
                            backgroundImage: FileImage(File(_imagePath.value)),
                          );
                        }

                        final imageUrl = profilecontroller.currentUser.value.profileImage;

                        if (imageUrl == null || imageUrl.isEmpty) {
                          return CircleAvatar(
                            radius: 50,
                            backgroundColor: Colors.grey.shade100,
                            child: Icon(
                              Icons.person_rounded,
                              size: 40,
                              color: Colors.grey.shade400,
                            ),
                          );
                        }

                        return CachedNetworkImage(
                          imageUrl: imageUrl,
                          imageBuilder: (context, imageProvider) => CircleAvatar(
                            radius: 50,
                            backgroundImage: imageProvider,
                          ),
                          placeholder: (context, url) => CircleAvatar(
                            radius: 50,
                            backgroundColor: Colors.grey.shade100,
                            child: LottieAnimation(
                              size: Size(100, 100), 
                              type: "circle_loading"
                            ),
                          ),
                          errorWidget: (context, url, error) => CircleAvatar(
                            radius: 50,
                            backgroundColor: Colors.grey.shade100,
                            child: Icon(
                              Icons.error_rounded,
                              color: Colors.grey.shade400,
                              size: 32,
                            ),
                          ),
                        );
                      }),
                    ),
                    // NÚT CHỈNH SỬA ẢNH - LUÔN HIỂN THỊ KHI Ở CHẾ ĐỘ EDIT
                    Positioned(
                      bottom: 4,
                      right: 4,
                      child: Obx(() => _isEdit.value 
                        ? Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Theme.of(context).colorScheme.background,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.15),
                                  blurRadius: 6,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: IconButton(
                              onPressed: () async {
                                if (!imagePickerController.isPicking.value) {
                                  final path = await imagePickerController.pickImageWithChoice(context);
                                  if (path.isNotEmpty) {
                                    _imagePath.value = path;
                                  }
                                }
                              },
                              icon: Icon(Icons.camera_alt_rounded, 
                                  color: Colors.white, size: 18),
                              padding: EdgeInsets.zero,
                            ),
                          )
                        : Container(),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                Obx(() {
                  final user = profilecontroller.currentUser.value;
                  return Column(
                    children: [
                      Text(
                        user.name ?? 'Chưa có tên',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        user.bio?.isNotEmpty == true 
                            ? user.bio! 
                            : "Chưa có giới thiệu",
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          fontSize: 12,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),

          SizedBox(height: 8),

          // Form Section
          Expanded(
            child: Container(
              padding: EdgeInsets.all(16),
              child: Column(
                children: [
                  // Thông tin cá nhân Header
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                      ),
                    ),
                    child: Text(
                      "Thông tin cá nhân",
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).primaryColor,
                        fontSize: 11,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  SizedBox(height: 12),

                  // Form Fields - SỬA QUAN TRỌNG: Đảm bảo TextField luôn enabled khi ở chế độ edit
                  Expanded(
                    child: _buildFormFields(),
                  ),

                  // Action Buttons
                  SizedBox(height: 16),
                  _buildActionButtons(),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
Widget _buildFormFields() {
  return Obx(() => ListView(
    children: [
      _buildTextFieldItem(
        context: context,
        icon: Icons.person_outline_rounded,
        label: "Họ tên",
        controller: nameController,
        focusNode: _nodeName,
        enabled: _isEdit.value, // QUAN TRỌNG: enabled phụ thuộc vào _isEdit.value
        isRequired: true,
      ),
      
      _buildTextFieldItem(
        context: context,
        icon: Icons.phone_iphone_rounded,
        label: "Số điện thoại",
        controller: phoneController,
        focusNode: _nodePhone,
        enabled: _isEdit.value, // QUAN TRỌNG: enabled phụ thuộc vào _isEdit.value
      ),
      
      _buildTextFieldItem(
        context: context,
        icon: Icons.info_outline_rounded,
        label: "Giới thiệu bản thân",
        controller: bioController,
        focusNode: _nodeBio,
        enabled: _isEdit.value, // QUAN TRỌNG: enabled phụ thuộc vào _isEdit.value
        maxLines: 3,
      ),
      
      _buildTextFieldItem(
        context: context,
        icon: Icons.email_outlined,
        label: "Email",
        controller: emailController,
        enabled: false, // Email luôn read-only
        isReadOnly: true,
      ),
    ],
  ));
}
Widget _buildActionButtons() {
  return Obx(() {
    if (_isEdit.value) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () {
                _isEdit.value = false;
                _loadUserData();
                _imagePath.value = "";
              },
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                side: BorderSide(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                ),
              ),
              child: Text(
                "Hủy",
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13,
                ),
              ),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: ElevatedButton(
              onPressed: _saveProfile,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shadowColor: Colors.transparent,
                padding: EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading.value 
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_rounded, size: 18),
                        SizedBox(width: 6),
                        Text(
                          "Lưu",
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      );
    } else {
      return Container(
        width: double.infinity,
        child: ElevatedButton(
          onPressed: () {
            _isEdit.value = true; // QUAN TRỌNG: Bật chế độ edit khi ấn nút này
            // Tự động focus vào field đầu tiên khi vào chế độ edit
            Future.delayed(Duration(milliseconds: 100), () {
              FocusScope.of(context).requestFocus(_nodeName);
            });
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).primaryColor,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.edit_rounded, size: 18),
              SizedBox(width: 6),
              Text(
                "Chỉnh sửa hồ sơ", // ĐỔI TÊN NÚT CHO RÕ NGHĨA
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }
  });
}
 Widget _buildTextFieldItem({
  required BuildContext context,
  required TextEditingController controller,
  required String label,
  required IconData icon,
  required bool enabled,
  FocusNode? focusNode,
  int maxLines = 1,
  bool isRequired = false,
  bool isReadOnly = false,
  bool autoFocus = false,
}) {
  return Container(
    margin: EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, 
                  color: Theme.of(context).primaryColor, 
                  size: 16),
            ),
            SizedBox(width: 10),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                fontSize: 12,
              ),
            ),
            if (isRequired) ... [
              SizedBox(width: 4),
              Text(
                "*",
                style: TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
          ],
        ),
        SizedBox(height: 6),
        TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: enabled && !isReadOnly,
          readOnly: isReadOnly,
          maxLines: maxLines,
          autofocus: autoFocus,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w400,
            fontSize: 13,
          ),
          decoration: InputDecoration(
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: Theme.of(context).colorScheme.outline.withOpacity(0.2),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: Theme.of(context).primaryColor,
                width: 1.5,
              ),
            ),
            filled: true,
            fillColor: enabled && !isReadOnly
                ? Theme.of(context).colorScheme.surface
                : Theme.of(context).colorScheme.onBackground.withOpacity(0.03),
            hintText: "Nhập $label",
            hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              fontSize: 13,
            ),
          ),
        ),
      ],
    ),
  );
}

  void _saveProfile() async {
    if (nameController.text.trim().isEmpty) {
      Get.snackbar(
        "Lỗi",
        "Vui lòng nhập họ tên",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16),
        borderRadius: 10,
        duration: Duration(seconds: 2),
      );
      return;
    }

    _isLoading.value = true;
    
    try {
      await profilecontroller.updatePRofile(
        _imagePath.value,
        nameController.text.trim(),
        phoneController.text.trim(),
        bioController.text.trim(),
      );
      
      _isEdit.value = false;
      _imagePath.value = "";
      
      Get.snackbar(
        "Thành công",
        "Cập nhật hồ sơ thành công",
        backgroundColor: Colors.green,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16),
        borderRadius: 10,
        duration: Duration(seconds: 2),
      );
    } catch (e) {
      Get.snackbar(
        "Lỗi",
        "Cập nhật thất bại: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        margin: EdgeInsets.all(16),
        borderRadius: 10,
        duration: Duration(seconds: 3),
      );
    } finally {
      _isLoading.value = false;
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Container(
          padding: EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.background,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.logout_rounded,
                  color: Colors.red,
                  size: 24,
                ),
              ),
              SizedBox(height: 12),
              Text(
                "Đăng xuất?",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              SizedBox(height: 6),
              Text(
                "Bạn có chắc chắn muốn đăng xuất?",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        "Hủy",
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        authcontroller.signOut();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        "Đăng xuất",
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _nodeName.dispose();
    _nodePhone.dispose();
    _nodeBio.dispose();
    nameController.dispose();
    phoneController.dispose();
    bioController.dispose();
    emailController.dispose();
    super.dispose();
  }
}