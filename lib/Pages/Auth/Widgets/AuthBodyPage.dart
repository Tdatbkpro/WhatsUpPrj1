import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:whats_up/Pages/Auth/Widgets/LoginForm.dart';
import 'package:whats_up/Pages/Auth/Widgets/SignupForm.dart';

class Authbodypage extends StatefulWidget {
  const Authbodypage({super.key});

  @override
  State<Authbodypage> createState() => _AuthbodypageState();
}

class _AuthbodypageState extends State<Authbodypage> {
  final RxBool isLogin = true.obs;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: 450),
      child: Card(
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Color(0xFF128C7E).withOpacity(0.9),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Obx(() => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Tab Selection
                Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildTabButton(
                          text: "Đăng nhập",
                          isActive: isLogin.value,
                          onTap: () => isLogin.value = true,
                        ),
                      ),
                      Expanded(
                        child: _buildTabButton(
                          text: "Đăng ký",
                          isActive: !isLogin.value,
                          onTap: () => isLogin.value = false,
                        ),
                      ),
                    ],
                  ),
                ),
                
                SizedBox(height: 24),
                
                // Form Content
                AnimatedSwitcher(
                  duration: Duration(milliseconds: 300),
                  child: isLogin.value
                      ? Loginform(key: ValueKey("login"))
                      : Signupform(key: ValueKey("signup")),
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }

  Widget _buildTabButton({
    required String text,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return AnimatedContainer(
      duration: Duration(milliseconds: 300),
      decoration: BoxDecoration(
        color: isActive ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        boxShadow: isActive
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ]
            : [],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                text,
                style: TextStyle(
                  color: isActive ? Color(0xFF128C7E) : Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}