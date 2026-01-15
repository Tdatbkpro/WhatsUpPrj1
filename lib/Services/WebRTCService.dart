// services/webrtc_service.dart
import 'dart:async';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class WebRTCService {
  late IO.Socket _socket;
  final String _serverUrl;
  final String _userId;
  final String _meetingId;
  final String _userName;

  MediaStream? _localStream;
  final Map<String, RTCPeerConnection> _peerConnections = {};
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};
  final Map<String, Connection> _connections = {};
  final Map<String, RTCSignalingState> _peerStates = {};
  final Map<String, String> _signalingStates = {};
  // Callbacks
  Function(MediaStream)? onLocalStream;
  Function(RTCVideoRenderer, Connection)? onRemoteStream;
  Function(String)? onUserJoined;
  Function(String)? onUserLeft;
  Function()? onCallEnded;
  Function(bool)? onAudioToggle;
  Function(bool)? onVideoToggle;
  Function(bool)? onConnectionFailed;

  bool _isFrontCamera = true;
  MediaStreamTrack? _currentVideoTrack;
  // Configuration
 static final Map<String, dynamic> _pcConfig = {
  "iceServers": [
    // ⭐⭐⭐ STUN servers - ƯU TIÊN CHO P2P
    {
      "urls": [
        "stun:stun.l.google.com:19302",
        "stun:stun1.l.google.com:19302",
        "stun:stun2.l.google.com:19302",
        "stun:stun3.l.google.com:19302",
        "stun:stun4.l.google.com:19302",
      ]
    },
    
    // ⭐⭐⭐ TỐI ƯU HÓA TURN SERVER CẤU HÌNH
    {
      "urls": [
        "turn:relay1.expressturn.com:3478?transport=udp",  // ⭐ DÙNG PORT 3478 THAY VÌ 3480
        "turn:relay1.expressturn.com:3478?transport=tcp",
        "turns:relay1.expressturn.com:5349?transport=tcp",  // ⭐ THÊM TLS
      ],
      "username": "000000002080017775",
      "credential": "qGxxm1Q+jQidUplPzxpsef5Jmps="
    },
    
    // ⭐⭐⭐ THÊM METERED TURN SERVER
    {
      "urls": [
        "turn:global.relay.metered.ca:80?transport=udp",
        "turn:global.relay.metered.ca:443?transport=tcp",
        "turns:global.relay.metered.ca:443?transport=tcp",
      ],
      "username": "154500fb0a95d5dcff6ae1bd",
      "credential": "ZCtdbL+Li5awsB5U"
    },
    
    // ⭐⭐⭐ THÊM TURN SERVER MIỄN PHÍ DỰ PHÒNG
    {
      "urls": "turn:openrelay.metered.ca:80",
      "username": "openrelayproject",
      "credential": "openrelayproject"
    },
  ],

  // ⭐⭐⭐ TỐI ƯU HÓA ICE
  "iceTransportPolicy": "all",
  "iceCandidatePoolSize": 3, // Giảm xuống 3 để tối ưu
  "bundlePolicy": "max-bundle",
  "rtcpMuxPolicy": "require",
  "sdpSemantics": "unified-plan",
};

  final Map<String, dynamic> _mediaConstraints = {
  "audio": {
    "echoCancellation": true,
    "noiseSuppression": true,
    "autoGainControl": true
  },
  "video": {
    "width": {"ideal": 640},
    "height": {"ideal": 480},
    "frameRate": {"ideal": 30},
    "facingMode": "user"
  }
};

  final Map<String, dynamic> _sdpConstraints = {
    "mandatory": {"OfferToReceiveAudio": true, "OfferToReceiveVideo": true},
    "optional": [],
  };

  WebRTCService({
    required String serverUrl,
    required String userId,
    required String meetingId,
    required String userName,
  }) : _serverUrl = serverUrl,
       _userId = userId,
       _meetingId = meetingId,
       _userName = userName;
  void _debugIceConfiguration() {
    print('🌐 ICE Configuration Debug:');
    print('   - Server count: ${_pcConfig["iceServers"].length}');
    
    int turnCount = 0;
    int stunCount = 0;
    
    for (var server in _pcConfig["iceServers"]) {
      final urls = server['urls'];
      final type = (urls is String ? urls : urls.toString()).contains('turn:') ? 'TURN' : 'STUN';
      
      print('   - $type Server: $urls');
      
      if (type == 'TURN') turnCount++;
      else stunCount++;
    }
    
    print('   - TURN servers: $turnCount');
    print('   - STUN servers: $stunCount');
    print('   - ICE Transport Policy: ${_pcConfig["iceTransportPolicy"]}');
  }
  Future<void> initialize() async {
  try {
    print('🎯 WebRTC Service Initialization Started');
    _debugIceConfiguration();
    await _initializeSocket();
    print('✅ Socket initialized');
    
    await _initializeMedia();
    print('✅ Media initialized');
    
    print('🎯 WebRTC Service Initialization Completed');
    
  } catch (e) {
    print('🔴 EXCEPTION in WebRTCService.initialize: $e');
    print('   - Error type: ${e.runtimeType}');
    
    // Gọi callback để thông báo lỗi
    onConnectionFailed?.call(true);
    
    rethrow;
  }
}
// Trong WebRTCService
bool _isSwitchingCamera = false;
Future<void> switchCameraWithIceRestart() async {
  if (_isSwitchingCamera) return;
  _isSwitchingCamera = true;
  
  try {
    if (_localStream == null) {
      print('⚠️ No local stream to switch camera');
      return;
    }

    // Lưu trạng thái audio và video
    final wasAudioEnabled = isAudioEnabled;
    final wasVideoEnabled = isVideoEnabled;
    
    // Toggle camera state
    _isFrontCamera = !_isFrontCamera;
    final facingMode = _isFrontCamera ? "user" : "environment";
    
    print('🔄 Switching camera to: $facingMode');

    // ⭐⭐⭐ QUAN TRỌNG: Dừng và dispose stream cũ TRƯỚC KHI lấy stream mới
    final oldStream = _localStream;
    
    // 1. Dừng tất cả tracks trong stream cũ
    if (oldStream != null) {
      print('🛑 Stopping old stream tracks...');
      for (final track in oldStream.getTracks()) {
        try {
          track.stop();
          print('   ✅ Stopped ${track.kind} track: ${track.id}');
        } catch (e) {
          print('   ⚠️ Error stopping track: $e');
        }
      }
      
      // Dispose stream cũ với delay để đảm bảo camera được đóng
      await Future.delayed(Duration(milliseconds: 300));
      
      try {
        oldStream.dispose();
        print('✅ Old stream disposed');
      } catch (e) {
        print('⚠️ Error disposing old stream: $e');
      }
    }
    
    // 2. Đợi camera được đóng hoàn toàn
    await Future.delayed(Duration(milliseconds: 500));
    
    // 3. Tạo stream mới
    final constraints = {
      "audio": {
        "echoCancellation": true,
        "noiseSuppression": true,
        "autoGainControl": true
      },
      "video": {
        "facingMode": facingMode,
        "width": {"ideal": 640},
        "height": {"ideal": 480},
        "frameRate": {"ideal": 30},
      }
    };

    print('📷 Getting new media stream...');
    try {
      _localStream = await navigator.mediaDevices.getUserMedia(constraints)
        .timeout(Duration(seconds: 5));
    } catch (e) {
      print('🔴 Error getting new stream: $e');
      
      // Thử lại với delay lâu hơn
      await Future.delayed(Duration(seconds: 1));
      _localStream = await navigator.mediaDevices.getUserMedia(constraints)
        .timeout(Duration(seconds: 5));
    }
    
    // 4. Khôi phục trạng thái
    if (!wasAudioEnabled) {
      for (final track in _localStream!.getAudioTracks()) {
        track.enabled = false;
      }
    }
    
    if (!wasVideoEnabled) {
      for (final track in _localStream!.getVideoTracks()) {
        track.enabled = false;
      }
    }

    // 5. Cập nhật UI
    if (onLocalStream != null) {
      onLocalStream!(_localStream!);
    }
    
    // 6. QUAN TRỌNG: Cập nhật tất cả peer connections với stream mới
    await _updateAllPeerConnectionsWithNewStream(_localStream!);
    
    print('✅ New stream created and updated');
    print('   Video tracks: ${_localStream!.getVideoTracks().length}');
    print('   Audio tracks: ${_localStream!.getAudioTracks().length}');
    
    print('🎉 Camera switched with ICE restart!');
    
  } catch (e) {
    print('🔴 Error switching camera: $e');
    _isFrontCamera = !_isFrontCamera; // Rollback
    
    // Thử khôi phục stream cũ
    await _recoverFromCameraSwitchError();
    
    rethrow;
  } finally {
    _isSwitchingCamera = false;
  }
}

Future<void> _updateAllPeerConnectionsWithNewStream(MediaStream newStream) async {
  try {
    print('🔄 Updating all peer connections with new stream...');
    
    final newVideoTrack = newStream.getVideoTracks().first;
    final newAudioTrack = newStream.getAudioTracks().first;
    
    for (final entry in _peerConnections.entries) {
      final userId = entry.key;
      final pc = entry.value;
      
      print('   Updating peer connection for: $userId');
      
      try {
        // Lấy tất cả senders
        final senders = await pc.getSenders();
        
        // Update video và audio tracks
        bool videoUpdated = false;
        bool audioUpdated = false;
        
        for (final sender in senders) {
          if (sender.track?.kind == 'video' && !videoUpdated) {
            try {
              await sender.replaceTrack(newVideoTrack);
              videoUpdated = true;
              print('     ✅ Video track replaced');
            } catch (e) {
              print('     ⚠️ Failed to replace video track: $e');
            }
          }
          
          if (sender.track?.kind == 'audio' && !audioUpdated) {
            try {
              await sender.replaceTrack(newAudioTrack);
              audioUpdated = true;
              print('     ✅ Audio track replaced');
            } catch (e) {
              print('     ⚠️ Failed to replace audio track: $e');
            }
          }
        }
        
        // Trigger ICE restart để update connection
        if (videoUpdated || audioUpdated) {
          await _triggerIceRestartForCameraSwitch(pc, userId);
        }
        
      } catch (e) {
        print('   🔴 Error updating peer connection: $e');
      }
    }
    
    print('✅ All peer connections updated');
    
  } catch (e) {
    print('🔴 Error in _updateAllPeerConnectionsWithNewStream: $e');
  }
}

Future<void> _triggerIceRestartForCameraSwitch(RTCPeerConnection pc, String userId) async {
  try {
    print('🔄 Triggering ICE restart for camera switch: $userId');
    
    // Tạo offer với iceRestart: true
    final offer = await pc.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
      'iceRestart': true, // QUAN TRỌNG: Force ICE restart
    });
    
    await pc.setLocalDescription(offer);
    
    print('📤 Sending ICE restart offer to: $userId');
    _socket.emit('offer', {
      'meetingId': _meetingId,
      'targetUserId': userId,
      'sdp': offer.sdp,
      'iceRestart': true,
      'cameraSwitch': true,
    });
    
  } catch (e) {
    print('❌ Error triggering ICE restart: $e');
  }
}

Future<void> _recoverFromCameraSwitchError() async {
  try {
    print('🔄 Attempting to recover from camera switch error...');
    
    // Thử lấy lại stream với front camera
    final constraints = {
      "audio": {
        "echoCancellation": true,
        "noiseSuppression": true,
        "autoGainControl": true
      },
      "video": {
        "facingMode": "user", // Luôn dùng front camera khi recover
        "width": {"ideal": 640},
        "height": {"ideal": 480},
        "frameRate": {"ideal": 30},
      }
    };
    
    await Future.delayed(Duration(seconds: 1));
    _localStream = await navigator.mediaDevices.getUserMedia(constraints);
    
    if (onLocalStream != null) {
      onLocalStream!(_localStream!);
    }
    
    print('✅ Camera recovered with front camera');
    
  } catch (e) {
    print('🔴 Failed to recover camera: $e');
  }
}
  Future<void> _initializeSocket() async {
  try {
    print('🔄 Initializing WebSocket connection...');
    
    _socket = IO.io(
      _serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .enableAutoConnect()
          .setQuery({
            'meetingId': _meetingId,
            'userId': _userId,
          })
          .build(),
    );

    _socket.on('connect', (_) {
      print('✅ Connected to signaling server');
      _joinMeeting();
    });

    _socket.on('user-joined', (data) {
      try {
        final String userId = data['userId'];
        final String userName = data['userName'] ?? 'User';
        print('👤 USER JOINED: $userName ($userId)');
        
        if (userId != _userId) {
          _onUserJoined(userId);
        }
      } catch (e) {
        print('🔴 Error in user-joined handler: $e');
      }
    });

    _socket.on('existing-users', (data) {
      try {
        final List<dynamic> users = data['users'] ?? [];
        print('📋 EXISTING USERS RECEIVED: ${users.length} users');
        
        for (final user in users) {
          final String userId = user['userId'];
          if (userId != _userId) {
            print('🔄 Creating connection for existing user: $userId');
            _onUserJoined(userId);
          }
        }
      } catch (e) {
        print('🔴 Error in existing-users handler: $e');
      }
    });

    _socket.on('offer', (data) async {
      try {
        final String fromUserId = data['fromUserId'];
        final String sdp = data['sdp'];
        print('📞 RECEIVED OFFER FROM: $fromUserId');
        await _handleOffer(fromUserId, sdp);
      } catch (e) {
        print('🔴 Error in offer handler: $e');
      }
    });

    _socket.on('answer', (data) async {
      try {
        final String fromUserId = data['fromUserId'];
        final String sdp = data['sdp'];
        print('📞 RECEIVED ANSWER FROM: $fromUserId');
        await _handleAnswer(fromUserId, sdp);
      } catch (e) {
        print('🔴 Error in answer handler: $e');
      }
    });

    _socket.on('ice-candidate', (data) async {
      try {
        final String fromUserId = data['fromUserId'];
        final dynamic candidate = data['candidate'];
        print('🧊 RECEIVED ICE CANDIDATE FROM: $fromUserId');
        await _handleIceCandidate(fromUserId, candidate);
      } catch (e) {
        print('🔴 Error in ice-candidate handler: $e');
      }
    });

    _socket.on('user-left', (data) {
      try {
        final String userId = data['userId'];
        print('👋 USER LEFT: $userId');
        _onUserLeft(userId);
      } catch (e) {
        print('🔴 Error in user-left handler: $e');
      }
    });

    _socket.on('error', (error) {
      print('🔴 Socket error: $error');
    });

    _socket.on('disconnect', (reason) {
      print('🔴 Socket disconnected: $reason');
    });

    _socket.connect();
    
  } catch (e) {
    print('🔴 EXCEPTION in _initializeSocket: $e');
    rethrow;
  }
}

void _joinMeeting() {
  _socket.emit('join-meeting', {
    'meetingId': _meetingId,
    'userId': _userId,
    'userName': _userName,
  });
  print('📤 Sent join-meeting event');
}

  // webrtc_service.dart
  Future<void> _initializeMedia() async {
  try {
    print('🎥 STARTING MEDIA INITIALIZATION...');
    
    final cameraPermission = await Permission.camera.status;
    final micPermission = await Permission.microphone.status;
    
    print('🔐 Current permissions - Camera: $cameraPermission, Microphone: $micPermission');
    
    MediaStream? stream;
    
    if (cameraPermission.isGranted && micPermission.isGranted) {
      print('🔄 Requesting camera and microphone with constraints...');
      try {
        // ✅ SỬA: Sử dụng _mediaConstraints
        stream = await navigator.mediaDevices.getUserMedia(_mediaConstraints)
          .timeout(Duration(seconds: 10));
      } catch (e) {
        print('🔴 Camera+Microphone failed, trying audio only...');
        stream = await navigator.mediaDevices.getUserMedia({
          'audio': _mediaConstraints['audio'],
          'video': false
        }).timeout(Duration(seconds: 10));
      }
    } else if (micPermission.isGranted) {
      print('🔄 Only microphone granted, audio only...');
      stream = await navigator.mediaDevices.getUserMedia({
        'audio': _mediaConstraints['audio'],
        'video': false
      }).timeout(Duration(seconds: 10));
    }
    
    if (stream != null) {
      _localStream = stream;
      print('✅ MEDIA SUCCESS!');
      print('   📊 Video tracks: ${stream.getVideoTracks().length}');
      print('   📊 Audio tracks: ${stream.getAudioTracks().length}');
      
      onLocalStream?.call(stream);
    } else {
      print('🔴 No media stream available');
      onLocalStream?.call(null as MediaStream);
    }
    
  } catch (e) {
    print('🔴 EXCEPTION in _initializeMedia: $e');
    try {
      onLocalStream?.call(null as MediaStream);
    } catch (e2) {
      print('🔴 Fallback failed: $e2');
    }
  }
}
  Future<void> _restartIce(String userId) async {
  try {
    print('🔄 Restarting ICE for: $userId');
    
    final pc = _peerConnections[userId];
    if (pc == null) {
      print('❌ No peer connection found for ICE restart');
      return;
    }

    // Đợi một chút trước khi restart
    await Future.delayed(Duration(seconds: 2));

    // Kiểm tra signaling state trước
    final currentState = _signalingStates[userId];
    print('   - Current signaling state before restart: $currentState');
    
    // Nếu đang ở trạng thái không ổn định, tạo connection mới
    if (currentState?.contains('have-local-offer') == true) {
      print('⚠️ Unstable state detected, recreating connection');
      await _recreatePeerConnection(userId);
      return;
    }

    // Tạo offer mới với iceRestart: true
    final offer = await pc.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
      'iceRestart': true,
    });
    
    await pc.setLocalDescription(offer);
    
    print('📤 Sending ICE restart offer to: $userId');
    _socket.emit('offer', {
      'meetingId': _meetingId,
      'targetUserId': userId,
      'sdp': offer.sdp,
      'renegotiation': true,
      'iceRestart': true,
    });
    
  } catch (e) {
    print('❌ Error restarting ICE: $e');
    
    // Fallback: tạo peer connection mới
    await _recreatePeerConnection(userId);
  }
}
// SỬA PHƯƠNG THỨC RESTART VỚI FALLBACK
Future<void> _restartIceWithFallback(String userId) async {
  try {
    print('🔄 Restarting ICE with P2P priority for: $userId');
    
    final pc = _peerConnections[userId];
    if (pc == null) return;

    // ⭐⭐⭐ 1. ƯU TIÊN: Tạo offer với iceRestart để thử lại P2P
    final offer = await pc.createOffer({
      "mandatory": {
        "OfferToReceiveAudio": true,
        "OfferToReceiveVideo": true,
        "IceRestart": true, // Force ICE restart
      },
      "optional": [],
    });
    
    await pc.setLocalDescription(offer);
    
    print('📤 Sending ICE restart offer (P2P priority)...');
    _socket.emit('offer', {
      'meetingId': _meetingId,
      'targetUserId': userId,
      'sdp': offer.sdp,
      'iceRestart': true,
    });
    
    // ⭐⭐⭐ 2. Nếu sau 10s vẫn failed, tăng cường TURN
    Timer(Duration(seconds: 10), () async {
      if (pc.iceConnectionState == 
          RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        print('🔄 P2P failed, enforcing TURN relay...');
        await _enforceTurnConnection(userId);
      }
    });
    
  } catch (e) {
    print('❌ Error in ICE restart: $e');
  }
}

Future<void> _enforceTurnConnection(String userId) async {
  try {
    print('🔄 Enforcing TURN relay connection for: $userId');
    
    // Tạo PC mới với chỉ TURN servers
    final turnOnlyConfig = {
      "iceServers": [
        {
          "urls": [
            "turn:global.relay.metered.ca:80?transport=udp",
            "turn:global.relay.metered.ca:443?transport=tcp",
            "turns:global.relay.metered.ca:443?transport=tcp",
          ],
          "username": "154500fb0a95d5dcff6ae1bd",
          "credential": "ZCtdbL+Li5awsB5U"
        },
      ],
      "iceTransportPolicy": "relay", // Chỉ dùng relay
    };
    
    // Đóng connection cũ
    final oldPc = _peerConnections[userId];
    oldPc?.close();
    _peerConnections.remove(userId);
    
    // Tạo connection mới
    final pc = await createPeerConnection(turnOnlyConfig, _sdpConstraints);
    _peerConnections[userId] = pc;
    
    // Thêm local tracks
    if (_localStream != null) {
      for (final track in _localStream!.getTracks()) {
        await pc.addTrack(track, _localStream!);
      }
    }
    
    // Tạo offer mới
    await _createOffer(userId);
    
    print('✅ TURN-only connection enforced');
    
  } catch (e) {
    print('❌ Error enforcing TURN: $e');
  }
}
Future<void> _recreatePeerConnection(String userId) async {
  try {
    print('🔄 Recreating peer connection for: $userId');
    
    // Đóng connection cũ
    final oldPc = _peerConnections[userId];
    if (oldPc != null) {
      oldPc.close();
      _peerConnections.remove(userId);
      _signalingStates.remove(userId);
    }
    
    // Đợi để đảm bảo cleanup hoàn tất
    await Future.delayed(Duration(seconds: 1));
    
    // Tạo connection mới với delay
    await Future.delayed(Duration(seconds: 2));
    await _onUserJoined(userId);
    
  } catch (e) {
    print('❌ Error recreating peer connection: $e');
  }
}
Future<String> _getConnectionType(RTCPeerConnection pc) async {
  try {
    final stats = await pc.getStats();
    String connectionType = 'Unknown';
    
    stats.forEach((report) {
      if (report.type == 'candidate-pair' && 
          report.values['state'] == 'succeeded') {
        final localCandidateId = report.values['localCandidateId'];
        final remoteCandidateId = report.values['remoteCandidateId'];
        
        // Tìm candidate types
        stats.forEach((candidateReport) {
          if (candidateReport.id == localCandidateId) {
            final candidate = candidateReport.values['candidate'];
            if (candidate?.contains('relay') == true) {
              connectionType = 'TURN Relay';
            } else if (candidate?.contains('srflx') == true) {
              connectionType = 'STUN (NAT)';
            } else if (candidate?.contains('host') == true) {
              connectionType = 'P2P Direct';
            }
          }
        });
      }
    });
    
    return connectionType;
  } catch (e) {
    return 'Unknown';
  }
}

  Future<RTCPeerConnection> _createPeerConnection(String userId) async {
  try {
    print('🔄 Creating peer connection for: $userId');
    
    // ✅ SỬA: Sử dụng _pcConfig và _sdpConstraints đã khai báo
    final pc = await createPeerConnection(_pcConfig, _sdpConstraints);
    print('✅ PeerConnection created - Using TURN servers');

    // Helper để debug candidate types
    String _getCandidateType(String candidate) {
      if (candidate.contains('relay')) return '🚀 RELAY';
      if (candidate.contains('srflx')) return '📡 SRFLX'; 
      if (candidate.contains('host')) return '💻 HOST';
      return '❓ UNKNOWN';
    }

    // ✅ ICE CANDIDATE HANDLER - DEBUG CHI TIẾT
    pc.onIceCandidate = (RTCIceCandidate? candidate) {
      if (candidate == null) {
        print('⚠️ ICE Candidate is null for $userId');
        return;
      }
      
      final candidateType = _getCandidateType(candidate.candidate!);
      print('🧊 ICE Candidate for $userId - Type: $candidateType');
      print('   - Candidate: ${candidate.candidate}');
      print('   - sdpMid: ${candidate.sdpMid}');
      
      // GỬI ICE CANDIDATE ĐI
      if (candidate.candidate != null && candidate.candidate!.isNotEmpty) {
        _socket.emit('ice-candidate', {
          'meetingId': _meetingId,
          'targetUserId': userId,
          'candidate': {
            'candidate': candidate.candidate,
            'sdpMid': candidate.sdpMid ?? '',
            'sdpMLineIndex': candidate.sdpMLineIndex ?? 0,
          },
        });
        
        // Log số lượng TURN candidates
        if (candidateType == '🚀 RELAY') {
          print('🎯 TURN RELAY CANDIDATE FOUND!');
        }
      }
    };

    // ✅ CẢI THIỆN ONTRACK HANDLER
    pc.onTrack = (RTCTrackEvent event) {
      print('🎬 REMOTE TRACK EVENT for $userId:');
      print('   - Track kind: ${event.track?.kind}');
      print('   - Track id: ${event.track?.id}');
      print('   - Streams count: ${event.streams.length}');
      
      if (event.streams.isNotEmpty) {
        for (final stream in event.streams) {
          print('   - Stream ID: ${stream.id}');
          print('   - Video tracks: ${stream.getVideoTracks().length}');
          print('   - Audio tracks: ${stream.getAudioTracks().length}');
          
          // DEBUG chi tiết tracks
          for (final track in stream.getVideoTracks()) {
            print('     🎥 Video: ${track.id}, enabled: ${track.enabled}');
          }
          for (final track in stream.getAudioTracks()) {
            print('     🎵 Audio: ${track.id}, enabled: ${track.enabled}');
          }
          
          if (stream.getVideoTracks().isNotEmpty || stream.getAudioTracks().isNotEmpty) {
            print('✅ ADDING REMOTE STREAM FOR $userId');
            _addRemoteStream(userId, stream);
            break;
          }
        }
      } else {
        print('❌ No streams in track event');
      }
    };

    // ✅ CẢI THIỆN ICE CONNECTION HANDLER
    pc.onIceConnectionState = (state) async {
  print('❄️ ICE Connection State for $userId: $state');
  
  switch (state) {
    case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
      print('🎉 🎉 🎉 PEER CONNECTION CONNECTED SUCCESSFULLY!');
      print('   - Connection type: ${await _getConnectionType(pc)}');
      break;
      
    case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
      print('🔴 ICE FAILED - Checking candidate types...');
      
      // ⭐⭐⭐ ƯU TIÊN: Đợi và thử lại tự động
      await Future.delayed(Duration(seconds: 2));
      
      if (pc.iceConnectionState == 
          RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
        print('🔄 Attempting ICE restart with fallback to relay...');
        await _restartIceWithFallback(userId);
      }
      break;
      
    case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
      print('🟡 ICE Disconnected - Waiting for recovery (5s)...');
      // Đợi 5s trước khi coi là failed
      await Future.delayed(Duration(seconds: 5));
      
      if (pc.iceConnectionState == 
          RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        print('🔴 Still disconnected, triggering reconnect...');
        _restartIceWithFallback(userId);
      }
      break;
    
    default:
      print('ℹ️ ICE State: $state');
  }
};

    // ✅ THÊM SIGNALING STATE HANDLER
      pc.onSignalingState = (state) {
        print('📶 Signaling State for $userId: $state');
        _signalingStates[userId] = state.toString();
      };
      pc.onIceGatheringState = (state) {
        print('🌐 ICE Gathering State: $state');
        
        if (state == RTCIceGatheringState.RTCIceGatheringStateComplete) {
          print('✅ ICE Gathering Complete');
          
          // ⭐⭐⭐ LOG TỔNG HỢP CANDIDATES
          int hostCount = 0;
          int srflxCount = 0;
          int relayCount = 0;
          
          // Thực tế cần getStats để đếm, nhưng có thể log tổng quát
          print('📊 Candidate Summary for $userId:');
          print('   - Expecting P2P candidates first');
          print('   - TURN candidates as fallback');
        }
      };
    // ✅ ADD LOCAL TRACKS
    if (_localStream != null) {
      print('🎯 Adding local tracks to peer connection...');
      for (final track in _localStream!.getTracks()) {
        try {
          await pc.addTrack(track, _localStream!);
          print('✅ Added ${track.kind} track: ${track.id}');
        } catch (e) {
          print('❌ Error adding ${track.kind} track: $e');
        }
      }
    } else {
      print('⚠️ No local stream available for peer connection');
    }

    return pc;
  } catch (e) {
    print('❌ Error creating peer connection for $userId: $e');
    rethrow;
  }
}
Future<void> _restartIceWithTurn(String userId) async {
  try {
    print('🔄 RESTARTING ICE WITH TURN for: $userId');
    
    final pc = _peerConnections[userId];
    if (pc == null) return;

    // Force ICE restart với TURN
    final offer = await pc.createOffer({
      "mandatory": {
        "OfferToReceiveAudio": true,
        "OfferToReceiveVideo": true,
        "IceRestart": true, // QUAN TRỌNG: Force ICE restart
      },
      "optional": [],
    });
    
    await pc.setLocalDescription(offer);
    
    print('📤 Sending ICE restart offer to: $userId');
    _socket.emit('offer', {
      'meetingId': _meetingId,
      'targetUserId': userId,
      'sdp': offer.sdp,
      'iceRestart': true,
    });
    
    print('✅ ICE restart triggered with TURN');
    
  } catch (e) {
    print('❌ Error in ICE restart: $e');
  }
}
Future<void> _onUserJoined(String userId) async {
  print('🔄 _onUserJoined CALLED for user: $userId');

  if (userId == _userId) {
    print('⏩ Skipping self connection');
    return;
  }

  // Kiểm tra nếu đã có peer connection cho user này
  if (_peerConnections.containsKey(userId)) {
    print('⏩ Peer connection already exists for: $userId');
    return;
  }

  // Đợi local stream ready
  if (_localStream == null) {
    print('⏳ Waiting for local stream...');
    await Future.delayed(Duration(seconds: 2));
  }

  if (_localStream == null) {
    print('❌ Local stream still not ready after waiting');
    return;
  }

  try {
    print('🔄 Creating peer connection for: $userId');
    final pc = await _createPeerConnection(userId);
    _peerConnections[userId] = pc;
    print('✅ Peer connection created and stored for: $userId');

    // ⭐⭐⭐ QUAN TRỌNG: Đồng bộ hóa bằng user ID ⭐⭐⭐
    // Ưu tiên user có ID nhỏ hơn tạo offer
    final shouldCreateOffer = _userId.compareTo(userId) < 0;
    
    print('🎯 Offer creation decision for $userId: $shouldCreateOffer');
    print('   - Local user ID: $_userId');
    print('   - Remote user ID: $userId');
    print('   - Comparison result: ${_userId.compareTo(userId)}');
    
    if (shouldCreateOffer) {
      print('🎯 This user creates offer (lower ID)');
      // Thêm delay để đảm bảo remote peer đã sẵn sàng
      await Future.delayed(Duration(seconds: 1));
      await _createOffer(userId);
    } else {
      print('⏳ Waiting for offer from other user...');
      // Không tạo offer, chỉ chờ offer từ user kia
    }
    
  } catch (e) {
    print('❌ Error in _onUserJoined for $userId: $e');
  }
}

  void _addRemoteStream(String userId, MediaStream stream) {
  try {
    print('🔄 _addRemoteStream called for: $userId');
    print('   - Stream ID: ${stream.id}');
    print('   - Video tracks: ${stream.getVideoTracks().length}');
    print('   - Audio tracks: ${stream.getAudioTracks().length}');
    
    // DEBUG: Kiểm tra chi tiết tracks
    for (final track in stream.getVideoTracks()) {
      print('   🎥 Video Track: ${track.id}, enabled: ${track.enabled}, readyState: ${track}');
    }
    for (final track in stream.getAudioTracks()) {
      print('   🎵 Audio Track: ${track.id}, enabled: ${track.enabled}, readyState: ${track}');
    }

    // KIỂM TRA NẾU ĐÃ CÓ RENDERER
    if (_remoteRenderers.containsKey(userId)) {
      print('🔄 Updating existing renderer for: $userId');
      final existingRenderer = _remoteRenderers[userId]!;
      existingRenderer.srcObject = stream;
      
      // Update connection
      final videoTracks = stream.getVideoTracks();
      final audioTracks = stream.getAudioTracks();
      
      _connections[userId] = Connection(
        userId: userId,
        name: _connections[userId]?.name ?? 'User $userId',
        audioEnabled: audioTracks.isNotEmpty ? audioTracks.first.enabled : false,
        videoEnabled: videoTracks.isNotEmpty ? videoTracks.first.enabled : false,
        renderer: existingRenderer,
      );
      
      // Gọi callback để update UI
      if (onRemoteStream != null) {
        onRemoteStream!(existingRenderer, _connections[userId]!);
        print('📡 onRemoteStream callback called for existing: $userId');
      }
      return;
    }

    // TẠO RENDERER MỚI
    final renderer = RTCVideoRenderer();
    
    renderer.initialize().then((_) {
      print('✅ Renderer initialized for $userId');
      
      // QUAN TRỌNG: Đảm bảo stream được gán trước khi tạo connection
      renderer.srcObject = stream;
      print('✅ Stream assigned to renderer');

      // ĐỢI một chút để renderer sẵn sàng
      Future.delayed(Duration(milliseconds: 100), () {
        final videoTracks = stream.getVideoTracks();
        final audioTracks = stream.getAudioTracks();
        
        print('🎯 Creating connection for $userId:');
        print('   - Video tracks: ${videoTracks.length}');
        print('   - Audio tracks: ${audioTracks.length}');

        final connection = Connection(
          userId: userId,
          name: 'User $userId', // Có thể cập nhật từ server sau
          audioEnabled: audioTracks.isNotEmpty ? audioTracks.first.enabled : false,
          videoEnabled: videoTracks.isNotEmpty ? videoTracks.first.enabled : false,
          renderer: renderer,
        );

        // LƯU CONNECTION
        _connections[userId] = connection;
        _remoteRenderers[userId] = renderer;

        print('✅ Remote connection created and stored for: $userId');
        
        // GỌI CALLBACK - QUAN TRỌNG: Đảm bảo UI được update
        if (onRemoteStream != null) {
          onRemoteStream!(renderer, connection);
          print('📡 onRemoteStream callback triggered for: $userId');
        } else {
          print('❌ onRemoteStream callback is NULL!');
        }
      });
      
    }).catchError((e) {
      print('🔴 Error initializing remote renderer: $e');
      renderer.dispose();
    });
    
  } catch (e) {
    print('🔴 EXCEPTION in _addRemoteStream: $e');
  }
}

  void _removeRemoteStream(String userId) {
    final renderer = _remoteRenderers[userId];
    if (renderer != null) {
      renderer.dispose();
      _remoteRenderers.remove(userId);
      _connections.remove(userId);
    }
  }

Future<void> _createOffer(String userId) async {
  print('🔄 _createOffer called for: $userId');
  
  final pc = _peerConnections[userId];
  if (pc == null) {
    print('❌ No peer connection for: $userId');
    return;
  }

  try {
    print('🔄 Creating SDP offer...');
    final offer = await pc.createOffer(_sdpConstraints);
    print('✅ SDP offer created');
    
    await pc.setLocalDescription(offer);
    print('✅ Local description set');

    print('📤 SENDING OFFER TO: $userId');
    _socket.emit('offer', {
      'meetingId': _meetingId,
      'targetUserId': userId,
      'sdp': offer.sdp,
    });
    print('✅ Offer sent via socket');
    
  } catch (e) {
    print('❌ Error creating offer for $userId: $e');
  }
}
// Thêm phương thức rollback
Future<void> _rollbackLocalOffer(String userId) async {
  try {
    final pc = _peerConnections[userId];
    if (pc == null) return;
    
    // Tạo offer rỗng để reset state
    print('🔄 Rolling back local offer for: $userId');
    await pc.setLocalDescription(RTCSessionDescription('', 'rollback'));
    
    // Đợi reset
    await Future.delayed(Duration(milliseconds: 200));
    
  } catch (e) {
    print('❌ Error rolling back local offer: $e');
  }
}
Future<void> _handleOffer(String userId, String sdp) async {
  print('🔄 _handleOffer CALLED from: $userId');
  
  // ⭐⭐⭐ KIỂM TRA TRẠNG THÁI TRƯỚC KHI XỬ LÝ ⭐⭐⭐
  final currentState = _signalingStates[userId];
  print('   - Current signaling state: $currentState');
  
  // Nếu đang có local offer, hủy nó trước
  if (currentState?.contains('have-local-offer') == true) {
    print('⚠️ Already have local offer, rolling back...');
    await _rollbackLocalOffer(userId);
  }
  
  // Tạo peer connection mới nếu chưa có
  if (_peerConnections[userId] == null) {
    print('🔄 Creating NEW peer connection for incoming offer from: $userId');
    await _onUserJoined(userId);
  }

  final pc = _peerConnections[userId];
  if (pc == null) {
    print('❌ Failed to create peer connection for: $userId');
    return;
  }

  try {
    print('🔄 Setting remote description (offer)...');
    await pc.setRemoteDescription(RTCSessionDescription(sdp, 'offer'));
    print('✅ Remote description set successfully');
    
    // ĐỢI signaling state ổn định
    await Future.delayed(Duration(milliseconds: 500));
    
    print('🔄 Creating answer...');
    final answer = await pc.createAnswer(_sdpConstraints);
    print('✅ Answer created: ${answer.sdp?.length ?? 0} bytes');
    
    print('🔄 Setting local description (answer)...');
    await pc.setLocalDescription(answer);
    print('✅ Local description set');
    
    print('📤 SENDING ANSWER TO: $userId');
    _socket.emit('answer', {
      'meetingId': _meetingId,
      'targetUserId': userId,
      'sdp': answer.sdp,
    });
    print('✅ Answer sent via socket');
    
  } catch (e) {
    print('❌ Error handling offer from $userId: $e');
    print('   - Error type: ${e.runtimeType}');
  }
}

Future<void> _handleAnswer(String userId, String sdp) async {
  print('📞 _handleAnswer CALLED from: $userId');
  
  final pc = _peerConnections[userId];
  if (pc == null) {
    print('❌ No peer connection for: $userId');
    return;
  }

  try {
    final currentState = _peerStates[userId];
    print('   - Current signaling state: $currentState');
    
    print('🔄 Setting remote description (answer)...');
    await pc.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));
    print('✅ Remote answer description set successfully');
    
    print('🎉 WebRTC connection established with $userId');
  } catch (e) {
    print('❌ Error handling answer from $userId: $e');
  }
}

  Future<void> _handleIceCandidate(String userId, dynamic candidateData) async {
  final pc = _peerConnections[userId];
  if (pc == null) {
    print('❌ No peer connection for ICE candidate: $userId');
    return;
  }

  try {
    print('🧊 Handling ICE candidate from: $userId');
    print('   - Candidate data: $candidateData');
    
    final candidate = RTCIceCandidate(
      candidateData['candidate'],
      candidateData['sdpMid'] ?? '',
      candidateData['sdpMLineIndex'] ?? 0,
    );
    
    await pc.addCandidate(candidate);
    print('✅ ICE candidate added successfully');
    
  } catch (e) {
    print('❌ Error handling ICE candidate from $userId: $e');
    print('   - Candidate data that failed: $candidateData');
  }
}

  void _onUserLeft(String userId) {
    print('User left: $userId');

    final pc = _peerConnections[userId];
    pc?.close();
    _peerConnections.remove(userId);
    _removeRemoteStream(userId);

    onUserLeft?.call(userId);
  }

  void _updateUserAudio(String userId, bool enabled) {
    if (_connections.containsKey(userId)) {
      _connections[userId] = _connections[userId]!.copyWith(
        audioEnabled: enabled,
      );
      onAudioToggle?.call(enabled);
    }
  }

  void _updateUserVideo(String userId, bool enabled) {
    if (_connections.containsKey(userId)) {
      _connections[userId] = _connections[userId]!.copyWith(
        videoEnabled: enabled,
      );
      onVideoToggle?.call(enabled);
    }
  }

  // Public methods
  void toggleAudio() {
    if (_localStream != null) {
      final audioTracks = _localStream!.getAudioTracks();
      final enabled = !(audioTracks.first.enabled);

      for (final track in audioTracks) {
        track.enabled = enabled;
      }

      _socket.emit('toggle-audio', {
        'meetingId': _meetingId,
        'enabled': enabled,
      });

      onAudioToggle?.call(enabled);
    }
  }

  void toggleVideo() {
    if (_localStream != null) {
      try {
        final videoTracks = _localStream!.getVideoTracks();

        // Kiểm tra nếu có video tracks
        if (videoTracks.isEmpty) {
          print('⚠️ No video tracks available');
          return;
        }

        final enabled = !(videoTracks.first.enabled);

        for (final track in videoTracks) {
          track.enabled = enabled;
          print('🎥 Video track ${track.id} enabled: $enabled');
        }

        // Gửi event đến server
        _socket.emit('toggle-video', {
          'meetingId': _meetingId,
          'enabled': enabled,
        });

        onVideoToggle?.call(enabled);
      } catch (e) {
        print('🔴 Error toggling video: $e');
      }
    } else {
      print('⚠️ Local stream is null');
    }
  }

  bool get isAudioEnabled {
    if (_localStream == null) return false;
    final audioTracks = _localStream!.getAudioTracks();
    return audioTracks.isNotEmpty ? audioTracks.first.enabled : false;
  }

  bool get isVideoEnabled {
    if (_localStream == null) return false;
    final videoTracks = _localStream!.getVideoTracks();
    return videoTracks.isNotEmpty ? videoTracks.first.enabled : false;
  }

  List<Connection> get connections => _connections.values.toList();

  bool _isEnding = false;

  void endCall() {
  if (_isEnding) {
    print('⚠️ Already ending call');
    return;
  }
  _isEnding = true;

  print('🔚 WebRTC endCall - Quick mode');

  // Gọi callback NGAY để UI pop
  if (onCallEnded != null) {
    try {
      print('📞 onCallEnded callback');
      onCallEnded!();
    } catch (e) {
      print('⚠️ Callback error: $e');
    }
  }

  // Cleanup sau
  _quickCleanup();
}

void _quickCleanup() async {
  try {
    // Gửi leave event
    try {
      _socket.emit('leave-meeting', {
        'meetingId': _meetingId,
        'userId': _userId,
      });
    } catch (_) {}

    // Đóng peer connections
    final pcs = Map.of(_peerConnections);
    _peerConnections.clear();
    
    for (final pc in pcs.values) {
      try {
        pc.close();
      } catch (_) {}
    }

    // Dispose renderers
    final renderers = Map.of(_remoteRenderers);
    _remoteRenderers.clear();
    
    for (final renderer in renderers.values) {
      try {
        renderer.srcObject = null;
        renderer.dispose();
      } catch (_) {}
    }

    // Dispose local stream
    if (_localStream != null) {
      try {
        final tracks = _localStream!.getTracks();
        for (final track in tracks) {
          try { track.stop(); } catch (_) {}
        }
        _localStream!.dispose();
      } catch (_) {}
      _localStream = null;
    }

    // Disconnect socket
    Future.delayed(Duration(milliseconds: 300), () {
      try {
        if (_socket.connected) {
          _socket.disconnect();
          _socket.close();
        }
      } catch (_) {}
    });

  } catch (e) {
    print('⚠️ Cleanup error: $e');
  } finally {
    _isEnding = false;
  }
}

  void reconnect() {
    _socket.connect();
  }
}

class Connection {
  final String userId;
  final String name;
  final bool audioEnabled;
  final bool videoEnabled;
  final RTCVideoRenderer renderer;

  Connection({
    required this.userId,
    required this.name,
    required this.audioEnabled,
    required this.videoEnabled,
    required this.renderer,
  });

  Connection copyWith({
    String? userId,
    String? name,
    bool? audioEnabled,
    bool? videoEnabled,
    RTCVideoRenderer? renderer,
  }) {
    return Connection(
      userId: userId ?? this.userId,
      name: name ?? this.name,
      audioEnabled: audioEnabled ?? this.audioEnabled,
      videoEnabled: videoEnabled ?? this.videoEnabled,
      renderer: renderer ?? this.renderer,
    );
  }
}
