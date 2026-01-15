import 'package:flutter/material.dart';
import 'package:whats_up/Pages/Auth/Widgets/AuthBodyPage.dart';
import 'package:whats_up/Pages/Welcome/Widgets/WelcomeHeadPage.dart';

class Authpage extends StatefulWidget {
  const Authpage({super.key});

  @override
  State<Authpage> createState() => _AuthpageState();
}

class _AuthpageState extends State<Authpage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF128C7E), // Màu xanh WhatsApp
              Color(0xFF075E54), // Màu xanh đậm
              Colors.white,
            ],
            stops: [0.0, 0.6, 0.9],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        children: [
                          SizedBox(height: constraints.maxHeight * 0.05),
                          Welcomeheadpage(),
                          SizedBox(height: 20),
                          Expanded(
                            child: Authbodypage(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}