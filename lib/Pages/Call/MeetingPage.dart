import 'dart:async';

import 'package:back_button_interceptor/back_button_interceptor.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:whats_up/Controller/CallController.dart';
import 'package:whats_up/Controller/ProfileController.dart';
import 'package:whats_up/Model/MeetingDetail.dart';
import 'package:whats_up/Pages/Call/Widgets/ControlMeetingPanel.dart';
import 'package:whats_up/Pages/Call/Widgets/RemoteConnection.dart';
import 'package:whats_up/Services/WebRTCService.dart';
import 'package:whats_up/Services/NetworkService.dart';

class MeetingPage extends StatefulWidget {
  final String meetingId;
  final String name;
  final Meetingdetail meetingDetail;
  final bool isInitiator;
  final VoidCallback? onMeetingEnd;
  
  const MeetingPage({
    Key? key,
    required this.meetingId,
    required this.name,
    required this.meetingDetail,
    this.isInitiator = false,
    this.onMeetingEnd,
  }) : super(key: key);

  @override
  State<MeetingPage> createState() => _MeetingPageState();
}

class _MeetingPageState extends State<MeetingPage> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Profilecontroller profileController = Get.put(Profilecontroller());
  final RTCVideoRenderer _localRenderer = RTCVideoRenderer();
  
  late WebRTCService _webRTCService;
  bool _isConnectionFailed = false;
  bool _isAudioEnabled = true;
  bool _isVideoEnabled = true;
  bool _isFrontCamera = true;
  List<Connection> _connections = [];
  MediaStream? _localStream;
  DateTime? _callStartTime;
  Timer? _callTimer;
  
  // TRACKING: Theo dõi xem đã có ai join chưa
  bool _hasAnyoneJoined = false;
  bool _isFirstConnection = true;

  @override
  void initState() {
    super.initState();
    _requestPermissionsAndInitialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      BackButtonInterceptor.add((stopDefaultButtonEvent, routeInfo) {
        _endCall();
        return true;
      });
    });
  }

  Future<void> _requestPermissionsAndInitialize() async {
    try {
      final cameraStatus = await Permission.camera.request();
      final micStatus = await Permission.microphone.request();
      
      if (cameraStatus.isGranted && micStatus.isGranted) {
        await _initializeMeeting();
      } else if (micStatus.isGranted) {
        await _initializeMeeting();
      }
    } catch (e) {
      print('🔴 Permission error: $e');
    }
  }

  Future<void> _initializeMeeting() async {
    try {
      await _localRenderer.initialize();
      
      final user = _auth.currentUser;
      if (user == null) return;
      
      final userInfo = await profileController.getUserById(user.uid);
      final serverUrl = await NetworkService.getServerUrl();
      _webRTCService = WebRTCService(
        serverUrl: serverUrl ?? "https://54cc6292cc39.ngrok-free.app ",
        userId: user.uid,
        meetingId: widget.meetingId,
        userName: userInfo?.name ?? widget.name,
      );

      _setupWebRTCListeners();
      await _webRTCService.initialize();
      _startCallTimer();

    } catch (e) {
      print('🔴 Init error: $e');
    }
  }
  bool _isSwitchingCamera = false;
void _switchCamera() async {
  if (_isSwitchingCamera) return;
  
  setState(() {
    _isSwitchingCamera = true;
  });
  
  final scaffoldMessenger = ScaffoldMessenger.of(context);
  
  try {
    // Hiển thị loading
    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
            SizedBox(width: 12),
            Text('Switching camera...'),
          ],
        ),
        duration: Duration(seconds: 5),
        backgroundColor: Colors.blueGrey[800],
      ),
    );

    // Sử dụng phương pháp với ICE restart
    await _webRTCService.switchCameraWithIceRestart();
    
    // Cập nhật state
    setState(() {
      _isFrontCamera = !_isFrontCamera;
    });
    
    // Hiển thị thành công
    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text(
              _isFrontCamera ? 'Front camera' : 'Back camera',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        duration: Duration(seconds: 2),
        backgroundColor: Colors.green,
      ),
    );
    
  } catch (e) {
    print('🔴 Error switching camera: $e');
    
    // Hiển thị lỗi
    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text(
              'Failed to switch camera',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        duration: Duration(seconds: 2),
        backgroundColor: Colors.red,
      ),
    );
    
    // Rollback UI
    setState(() {
      _isFrontCamera = !_isFrontCamera;
    });
    
  } finally {
    if (mounted) {
      setState(() {
        _isSwitchingCamera = false;
      });
    }
  }
}
  void _setupWebRTCListeners() {
    _webRTCService.onLocalStream = (stream) {
      _localStream = stream;
      _localRenderer.srcObject = stream;
      
      if (mounted) {
        setState(() {});
      }
    };

    _webRTCService.onRemoteStream = (renderer, connection) {
      if (mounted) {
        setState(() {
          final existingIndex = _connections.indexWhere((conn) => conn.userId == connection.userId);
          if (existingIndex >= 0) {
            _connections[existingIndex] = connection;
          } else {
            _connections.add(connection);
          }
          
          // ⭐⭐⭐ QUAN TRỌNG: Đánh dấu đã có người join
          if (_isFirstConnection) {
            _hasAnyoneJoined = true;
            _isFirstConnection = false;
            print('🎉 FIRST USER JOINED: ${connection.name}');
          }
        });
      }
    };

    _webRTCService.onUserJoined = (userName) {
      _showSnackBar('$userName joined');
    };

    _webRTCService.onUserLeft = (userId) {
      if (mounted) {
        setState(() {
          _connections.removeWhere((conn) => conn.userId == userId);
        });
      }
      _showSnackBar('User left');
    };

    _webRTCService.onAudioToggle = (enabled) {
      if (mounted) {
        setState(() { _isAudioEnabled = enabled; });
      }
    };

    _webRTCService.onVideoToggle = (enabled) {
      if (mounted) {
        setState(() { _isVideoEnabled = enabled; });
      }
    };

    _webRTCService.onCallEnded = () {
      _endCall();
    };

    _webRTCService.onConnectionFailed = (failed) {
      if (mounted) {
        setState(() { _isConnectionFailed = failed; });
      }
    };
  }

  void _startCallTimer() {
    _callStartTime = DateTime.now();
    _callTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (mounted) setState(() {});
    });
  }

  String _getCallDuration() {
    if (_callStartTime == null) return '00:00';
    
    final duration = DateTime.now().difference(_callStartTime!);
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    
    if (duration.inHours > 0) {
      final hours = duration.inHours.toString().padLeft(2, '0');
      return '$hours:$minutes:$seconds';
    }
    
    return '$minutes:$seconds';
  }

  void _toggleAudio() {
    _webRTCService.toggleAudio();
    setState(() {
      _isAudioEnabled = _webRTCService.isAudioEnabled;
    });
  }

  void _toggleVideo() {
    _webRTCService.toggleVideo();
    setState(() {
      _isVideoEnabled = _webRTCService.isVideoEnabled;
    });
  }

  void _reconnect() {
    _webRTCService.reconnect();
    setState(() { _isConnectionFailed = false; });
  }

  bool _isEndingCallUI = false;

  void _endCall() {
    if (_isEndingCallUI) return;
    _isEndingCallUI = true;
    widget.onMeetingEnd?.call();
    
    final callId = widget.meetingId;
    final isCaller = widget.isInitiator;
    
    print('🚪 End call pressed');
    print('   Is Caller: $isCaller');
    print('   Has Anyone Joined: $_hasAnyoneJoined');
    print('   Current Connections: ${_connections.length}');

    // 1. Pop page NGAY LẬP TỨC
    Future.microtask(() {
      try {
        if (Navigator.canPop(context)) {
          Navigator.of(context).pop();
        } else {
          Get.back();
        }
      } catch (e) {
        Get.back();
      }
    });

    // 2. End WebRTC và cập nhật trạng thái
    Future.delayed(Duration(milliseconds: 100), () {
      try {
        _callTimer?.cancel();
        _callTimer = null;
        _webRTCService.endCall();
        
        final callController = Get.find<CallController>();
        
        if (!_hasAnyoneJoined) {
          // Call thất bại/chưa thành công
          print('❌ Call failed/not connected - CANCELLING');
          if (isCaller) {
            callController.cancelCall(callId, reason: 'Call ended before connection');
          } else {
            callController.cancelCall(callId, reason: 'Receiver declined/left');
          }
        } else {
          // Call đã thành công, có người tham gia
          print('✅ Call was successful - ENDING NORMALLY');
          callController.endCallForBoth(callId);
        }
      } catch (e) {
        print('❌ WebRTC end error: $e');
      }
    });

    // Reset flag
    Future.delayed(Duration(seconds: 2), () {
      _isEndingCallUI = false;
    });
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: TextStyle(color: Colors.white)),
        duration: Duration(seconds: 2),
        backgroundColor: Colors.blueGrey[800],
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _callTimer?.cancel();
    _localRenderer.dispose();
    _webRTCService.endCall();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: _buildMeetingRoom(),
      bottomNavigationBar: ControlMeetingPanel(
        onMeetingEnd: _endCall,
        onToggleAudio: _toggleAudio,
        onToggleVideo: _toggleVideo,
        audioEnabled: _isAudioEnabled,
        videoEnabled: _isVideoEnabled,
        isConnectionFailed: _isConnectionFailed,
        onSwitchCamera: _switchCamera,
        isSwitchingCamera: _isSwitchingCamera,
      ),
    );
  }

  Widget _buildMeetingRoom() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF0A0A0A),
            Color(0xFF1A1A1A),
            Color(0xFF0A0A0A),
          ],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Top bar - Modern design
            _buildTopBar(),
            
            // Main content
            Expanded(
              child: _connections.isEmpty
                  ? _buildWaitingScreen()
                  : _buildRemoteConnections(),
            ),

            // Local preview - Floating style
            _buildLocalPreview(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Call info
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Meeting ID',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1,
                ),
              ),
              SizedBox(height: 2),
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      widget.meetingId.substring(0, 8),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.copy, size: 12, color: Colors.white.withOpacity(0.5)),
                ],
              ),
            ],
          ),
          
          // Duration and participants
          Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _connections.isNotEmpty ? Colors.green : Colors.orange,
                    ),
                  ),
                  Text(
                    _getCallDuration(),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      fontFamily: 'RobotoMono',
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(Icons.people, size: 12, color: Colors.white.withOpacity(0.7)),
                    SizedBox(width: 4),
                    Text(
                      '${_connections.length + 1}',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Animated ring
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Colors.blueAccent.withOpacity(0.2),
                  Colors.transparent,
                ],
                stops: [0.5, 1.0],
              ),
              border: Border.all(
                color: Colors.blueAccent.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Pulsing animation
                Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.blueAccent.withOpacity(0.8),
                        Colors.lightBlueAccent.withOpacity(0.8),
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blueAccent.withOpacity(0.5),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.videocam_rounded,
                    size: 40,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          
          SizedBox(height: 40),
          
          // Title with typing effect style
          Text(
            "Waiting for participants",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w300,
              letterSpacing: 0.5,
            ),
          ),
          
          SizedBox(height: 12),
          
          // Subtitle
          Text(
            "Share this meeting ID to invite others",
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 14,
              fontWeight: FontWeight.w300,
            ),
          ),
          
          SizedBox(height: 30),
          
          // Meeting ID with glow effect
          Container(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.white.withOpacity(0.05),
                  Colors.white.withOpacity(0.02),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withOpacity(0.1),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.blueAccent.withOpacity(0.1),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.link, size: 16, color: Colors.white.withOpacity(0.6)),
                SizedBox(width: 12),
                Text(
                  widget.meetingId,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Meeting ID copied to clipboard'),
                        backgroundColor: Colors.green,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.copy, size: 14, color: Colors.white.withOpacity(0.7)),
                  ),
                ),
              ],
            ),
          ),
          
          SizedBox(height: 40),
          
          // Status indicators
          Container(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white.withOpacity(0.1),
              ),
            ),
            child: Column(
              children: [
                _buildStatusItem(
                  icon: Icons.videocam,
                  label: 'Camera',
                  isReady: _localStream?.getVideoTracks().isNotEmpty ?? false,
                ),
                SizedBox(height: 12),
                _buildStatusItem(
                  icon: Icons.mic,
                  label: 'Microphone',
                  isReady: _localStream?.getAudioTracks().isNotEmpty ?? false,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusItem({
    required IconData icon,
    required String label,
    required bool isReady,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isReady ? Colors.green : Colors.orange,
            ),
            SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.8),
                fontSize: 14,
              ),
            ),
          ],
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isReady ? Colors.green.withOpacity(0.2) : Colors.orange.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            isReady ? 'Ready' : 'Checking...',
            style: TextStyle(
              color: isReady ? Colors.green : Colors.orange,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRemoteConnections() {
    int crossAxisCount = _connections.length < 3 ? 1 : 2;
    
    return GridView.builder(
      padding: EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.75,
      ),
      itemCount: _connections.length,
      itemBuilder: (context, index) {
        return RemoteConnection(
          remoteRenderer: _connections[index].renderer,
          connection: _connections[index],
        );
      },
    );
  }

 // Trong MeetingPage, sửa phương thức _buildLocalPreview
Widget _buildLocalPreview() {
  return Container(
    height: 160, // Fixed height to prevent overflow
    child: Align(
      alignment: Alignment.bottomRight,
      child: AnimatedContainer(
        duration: Duration(milliseconds: 300),
        margin: EdgeInsets.all(16),
        width: 120,
        height: 160,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: (_localStream?.getVideoTracks().isNotEmpty ?? false) 
                ? Colors.green 
                : Colors.red.withOpacity(0.5),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 20,
              spreadRadius: 5,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(
            children: [
              // Video preview
              if (_localStream?.getVideoTracks().isNotEmpty ?? false)
                RTCVideoView(
                  _localRenderer,
                  objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  mirror: _isFrontCamera, // Mirror chỉ cho front camera
                )
              else
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.grey[900]!,
                        Colors.grey[800]!,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.videocam_off,
                        color: Colors.white.withOpacity(0.4),
                        size: 32,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Camera Off',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.5),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              
              // Status overlays
              Positioned(
                top: 8,
                left: 8,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.mic,
                        size: 10,
                        color: _isAudioEnabled ? Colors.white : Colors.red,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'You',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              if (!_isAudioEnabled)
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: Colors.black.withOpacity(0.5),
                    child: Center(
                      child: Container(
                        padding: EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.8),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.mic_off,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
}