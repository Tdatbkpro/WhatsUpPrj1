// services/SocketService.dart
import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as IO;

class SocketService {
  static final SocketService _instance = SocketService._internal();
  factory SocketService() => _instance;
  SocketService._internal();

  IO.Socket? _socket;
  String? _userId;
  bool _isConnected = false;

  // Callbacks for WebRTC
  Function(Map<String, dynamic>)? onCallMade;
  Function(Map<String, dynamic>)? onAnswerMade;
  Function(Map<String, dynamic>)? onIceCandidate;
  Function(Map<String, dynamic>)? onCallRejected;
  Function(Map<String, dynamic>)? onCallEnded;

  Future<void> initialize(String serverUrl, String userId) async {
    try {
      print('🔄 Initializing socket for user: $userId');
      
      if (_socket != null && _isConnected) {
        print('✅ Socket already connected');
        return;
      }

      _socket = IO.io(
        serverUrl,
        IO.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .setTimeout(30000)
          .enableForceNew()
          .build(),
      );
      
      _userId = userId;
      _setupSocketListeners();
      await _connect();
      
    } catch (e) {
      print('❌ Socket initialization failed: $e');
      rethrow;
    }
  }

  Future<void> _connect() async {
    final completer = Completer<void>();
    
    _socket!.onConnect((_) {
      print('✅ Socket connected for user: $_userId');
      _isConnected = true;
      
      // REGISTER USER với server
      _socket!.emit('register', _userId);
      
      if (!completer.isCompleted) completer.complete();
    });

    _socket!.onConnectError((error) {
      print('❌ Socket connection error: $error');
      if (!completer.isCompleted) completer.completeError(error ?? 'Connection error');
    });

    _socket!.onDisconnect((_) {
      print('🔌 Socket disconnected');
      _isConnected = false;
    });

    // Kết nối thủ công
    _socket!.connect();

    // Timeout
    Timer(Duration(seconds: 10), () {
      if (!completer.isCompleted) {
        completer.completeError('Connection timeout');
      }
    });

    await completer.future;
  }

  void _setupSocketListeners() {
    _socket!.on('registered', (data) {
      print('✅ User registered with server: $_userId');
    });

    _socket!.on('call-made', (data) {
      print('📞 Incoming call received: ${data['caller']}');
      onCallMade?.call(data);
    });

    _socket!.on('answer-made', (data) {
      print('✅ Answer received: ${data['answerer']}');
      onAnswerMade?.call(data);
    });

    _socket!.on('ice-candidate', (data) {
      print('🧊 ICE candidate received');
      onIceCandidate?.call(data);
    });

    _socket!.on('call-rejected', (data) {
      print('❌ Call rejected: ${data['reason']}');
      onCallRejected?.call(data);
    });

    _socket!.on('call-ended', (data) {
      print('📞 Call ended: ${data['reason']}');
      onCallEnded?.call(data);
    });

    _socket!.on('user-offline', (data) {
      print('🔴 User offline: ${data['target']}');
    });
  }

  // Method để gửi events
  void callUser(String targetUserId, String sdp, String type) {
    _socket!.emit('call-user', {
      'target': targetUserId,
      'sdp': sdp,
      'type': type,
    });
  }

  void makeAnswer(String targetUserId, String sdp, String type) {
    _socket!.emit('make-answer', {
      'target': targetUserId,
      'sdp': sdp,
      'type': type,
    });
  }

  void sendIceCandidate(String targetUserId, String candidate, String sdpMid, int sdpMLineIndex) {
    _socket!.emit('ice-candidate', {
      'target': targetUserId,
      'candidate': candidate,
      'sdpMid': sdpMid,
      'sdpMLineIndex': sdpMLineIndex,
    });
  }

  void rejectCall(String targetUserId, String reason) {
    _socket!.emit('reject-call', {
      'target': targetUserId,
      'reason': reason,
    });
  }

  void endCall(String targetUserId, String reason) {
    _socket!.emit('end-call', {
      'target': targetUserId,
      'reason': reason,
    });
  }

  bool get isConnected => _isConnected;
  String? get userId => _userId;

  void dispose() {
    _socket?.disconnect();
    _socket = null;
    _isConnected = false;
    _userId = null;
  }
}