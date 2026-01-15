import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:whats_up/Config/PagePath.dart';
import 'package:whats_up/Config/Themes.dart';
import 'package:whats_up/Model/MeetingDetail.dart';
import 'package:whats_up/Pages/Call/MeetingPage.dart';
import 'package:whats_up/Pages/Chat/Voice/Globals.dart';
import 'package:whats_up/Pages/SplacePage/SplacePage.dart';
import 'package:whats_up/Services/FCMService.dart';
import 'package:whats_up/Services/NetworkService.dart';
import 'package:whats_up/Services/ServerConfigPage.dart';
import 'package:whats_up/firebase_options.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:whats_up/Controller/CallController.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:whats_up/Services/GlobalConfigButton.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart'; // ⭐⭐⭐ THÊM

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Future.wait<void>([
    SharedPreferences.getInstance(),
    _initializeFirebase(),
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]),
  ], eagerError: true);

  // ⭐⭐⭐ KHỞI TẠO CALLKIT TRƯỚC KHI RUN APP
  await _initializeCallKit();

  Get.put(CallController(), permanent: true);

  runApp(const MyApp());
}

Future<void> _initializeFirebase() async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
}

// ⭐⭐⭐ THÊM: KHỞI TẠO CALLKIT
Future<void> _initializeCallKit() async {
  try {
    print('🎧 Initializing CallKit...');
    
    // Request notification permission cho CallKit
    await FlutterCallkitIncoming.requestNotificationPermission({
      "title": "Notification permission",
      "rationaleMessagePermission": "Notification permission is required to show incoming calls.",
      "postNotificationMessageRequired": "Please allow notification permission from settings."
    });
    
    // Cleanup các call cũ
    await FlutterCallkitIncoming.endAllCalls();
    
    print('✅ CallKit initialized');
  } catch (e) {
    print('❌ Error initializing CallKit: $e');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  Timer? _heartbeatTimer;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  Widget? _initialScreen;
  bool _isChecking = true;
  OverlayEntry? _floatingButtonEntry;
  bool _showFloatingButton = true;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkConnection();
  }

  Future<void> _checkConnection() async {
    try {
      print('🔍 Bắt đầu kiểm tra kết nối...');
      
      final hasUrl = await NetworkService.hasConfiguredServer();
      
      if (!hasUrl) {
        print('⚠️ Chưa có URL server');
        setState(() {
          _initialScreen = const ServerConfigPage();
          _isChecking = false;
        });
        _addFloatingButtonOverlay();
        return;
      }
      
      final url = await NetworkService.getServerUrl();
      
      if (url == null || url.isEmpty) {
        print('⚠️ URL server null hoặc rỗng');
        setState(() {
          _initialScreen = const ServerConfigPage();
          _isChecking = false;
        });
        _addFloatingButtonOverlay();
        return;
      }
      
      print('🔍 Đang kiểm tra kết nối đến: $url');
      
      final canConnect = await NetworkService.checkConnection(url);
      
      if (canConnect) {
        print('✅ Có kết nối đến server, vào app...');
        
        setState(() {
          _initialScreen = const Splacepage();
          _isChecking = false;
        });
        
        // ⭐⭐⭐ SỬA LẠI: ĐỢI APP BUILT XONG RỒI MỚI INIT SERVICES
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          await _initializeServices();
          await _delayedHeartbeatInit();
          await _initializeSupabaseIfNeeded(url);
          
          // Thêm floating button sau khi init
          _addFloatingButtonOverlay();
        });
        
      } else {
        print('❌ Không thể kết nối đến server');
        setState(() {
          _initialScreen = const ServerConfigPage();
          _isChecking = false;
        });
        _addFloatingButtonOverlay();
      }
    } catch (e) {
      print('🔥 Lỗi khi kiểm tra kết nối: $e');
      setState(() {
        _initialScreen = const ServerConfigPage();
        _isChecking = false;
      });
      _addFloatingButtonOverlay();
    }
  }

  // 🔥 THÊM OVERLAY BUTTON
  void _addFloatingButtonOverlay() {
    if (_floatingButtonEntry != null) {
      _floatingButtonEntry?.remove();
    }
    
    _floatingButtonEntry = OverlayEntry(
      builder: (context) => Positioned(
        bottom: 80,
        right: 20,
        child: GlobalConfigButton(
          onPressed: _openServerConfig,
          onDragUpdate: (details) {
            _floatingButtonEntry?.markNeedsBuild();
          },
        ),
      ),
    );
    
    // Thêm vào overlay sau khi app khởi tạo
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_navigatorKey.currentContext != null && _showFloatingButton) {
        Overlay.of(_navigatorKey.currentContext!).insert(_floatingButtonEntry!);
      }
    });
  }

  // 🔥 MỞ SERVER CONFIG
  void _openServerConfig() async {
    // Ẩn floating button tạm thời
    _floatingButtonEntry?.remove();
    
    final result = await Get.to(
      () => ServerConfigPage(
        onConfigChanged: (hasConnection) {
          if (hasConnection) {
            setState(() {
              _initialScreen = const Splacepage();
            });
          }
        },
      ),
      fullscreenDialog: true,
      transition: Transition.cupertinoDialog,
    );
    
    // Hiện lại floating button
    if (_showFloatingButton) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_navigatorKey.currentContext != null) {
          Overlay.of(_navigatorKey.currentContext!).insert(_floatingButtonEntry!);
        }
      });
    }
  }

  Future<void> _initializeSupabaseIfNeeded(String url) async {
    try {
      if (url.contains('supabase.co')) {
        await Supabase.initialize(
          url: url,
          anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imxhcm1xcHlyZHNwZHN6a3ZlbmxuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTI2NDQwNzIsImV4cCI6MjA2ODIyMDA3Mn0.kmV8iAcmOO_4rTxV4iqBbXLRSEsptWLTCUFoVzLt5ho',
        );
        print('✅ Supabase đã khởi tạo');
      }
    } catch (e) {
      print('⚠️ Lỗi khởi tạo Supabase: $e');
    }
  }

  // ⭐⭐⭐ SỬA LẠI: TÁCH THÀNH PHƯƠNG THỨC RIÊNG
  Future<void> _initializeServices() async {
    try {
      print('🛠️ Initializing services...');
      
      // 1. Khởi tạo Globals
      await Globals.init();
      
      // 2. Khởi tạo FCMService
      Get.put(FCMService(), permanent: true);
      await Get.find<FCMService>().initialize();
      
      // 3. Khởi tạo CallController và CallKit
      final callController = Get.find<CallController>();
      await callController.initializeCallKit();
      
      // ⭐⭐⭐ 4. KIỂM TRA ACTIVE CALLS KHI APP START
      await _checkForActiveCallsOnStart();
      
      print('✅ All services initialized');
      
    } catch (e) {
      print('❌ Lỗi khởi tạo services: $e');
    }
  }
  
  // ⭐⭐⭐ THÊM: KIỂM TRA CALLS KHI APP START
  Future<void> _checkForActiveCallsOnStart() async {
    try {
      print('🔍 Checking for active calls on app start...');
      
      final activeCalls = await FlutterCallkitIncoming.activeCalls();
      if (activeCalls.isNotEmpty) {
        print('📞 Found active calls: ${activeCalls.length}');
        
        // Nếu có active call, điều hướng đến màn hình call
        for (final call in activeCalls) {
          final callId = call['id']?.toString();
          final extra = call['extra'] as Map<String, dynamic>?;
          
          if (callId != null && extra != null) {
            final meetingId = extra['meetingId']?.toString();
            final callerName = extra['nameCaller']?.toString() ?? 'Người gọi';
            
            if (meetingId != null && meetingId.isNotEmpty) {
              print('🎯 Navigating to active call: $callId');
              
              WidgetsBinding.instance.addPostFrameCallback((_) {
                Get.offAll(() => MeetingPage(
                  meetingDetail: Meetingdetail(
                    hostId: extra['callerId']?.toString() ?? '',
                    hostName: callerName,
                    id: meetingId,
                  ),
                  meetingId: meetingId,
                  name: callerName,
                  isInitiator: false,
                ));
              });
              
              break;
            }
          }
        }
      }
    } catch (e) {
      print('❌ Error checking active calls on start: $e');
    }
  }

  // ⭐⭐⭐ SỬA LẠI: TÁCH THÀNH PHƯƠNG THỨC RIÊNG
  Future<void> _delayedHeartbeatInit() async {
    await Future.delayed(const Duration(seconds: 3));
    _updateStatus("online");
    _startHeartbeat();
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      _updateLastOnline();
    });
  }

  void _updateStatus(String status) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection("user")
            .doc(user.uid)
            .set({
              "status": status,
              "lastOnlineStatus": DateTime.now().toIso8601String(),
            }, SetOptions(merge: true));
      } catch (e) {
        print("Lỗi update status: $e");
      }
    }
  }

  void _updateLastOnline() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        await FirebaseFirestore.instance
            .collection("user")
            .doc(user.uid)
            .update({
              "lastOnlineStatus": DateTime.now().toIso8601String(),
            });
      } catch (e) {
        print("Lỗi update last online: $e");
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        print('📱 App resumed');
        _updateStatus("online");
        _startHeartbeat();
        
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          try {
            // Kiểm tra kết nối server
            final hasUrl = await NetworkService.hasConfiguredServer();
            if (hasUrl) {
              final url = await NetworkService.getServerUrl();
              if (url != null) {
                final canConnect = await NetworkService.checkConnection(url);
                if (!canConnect) {
                  Get.offAll(() => const ServerConfigPage());
                  _addFloatingButtonOverlay();
                }
              }
            }
            
            // ⭐⭐⭐ QUAN TRỌNG: KIỂM TRA CALLS KHI APP RESUMED
            final callController = Get.find<CallController>();
            await callController.checkForActiveCallOnResume();
            
          } catch (e) {
            print('❌ Lỗi kiểm tra kết nối khi resume: $e');
          }
        });
        break;
        
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        print('📱 App backgrounded');
        _updateStatus("offline");
        _heartbeatTimer?.cancel();
        break;
        
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  void dispose() {
    print('🔚 App disposing...');
    WidgetsBinding.instance.removeObserver(this);
    _heartbeatTimer?.cancel();
    _floatingButtonEntry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 20),
                Text(
                  'Đang kiểm tra kết nối...',
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Whats Up',
      getPages: pagePath,
      navigatorKey: _navigatorKey,
      home: _initialScreen ?? const Splacepage(),
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: ThemeMode.dark,
      builder: (context, child) {
        return Overlay(
          initialEntries: [
            OverlayEntry(
              builder: (context) => child!,
            ),
          ],
        );
      },
    );
  }
}