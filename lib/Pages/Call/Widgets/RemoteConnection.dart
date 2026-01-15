import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:whats_up/Services/WebRTCService.dart';

class RemoteConnection extends StatefulWidget {
  final RTCVideoRenderer remoteRenderer;
  final Connection connection;

  const RemoteConnection({
    Key? key,
    required this.remoteRenderer,
    required this.connection,
  }) : super(key: key);

  @override
  State<RemoteConnection> createState() => _RemoteConnectionState();
}

class _RemoteConnectionState extends State<RemoteConnection> {
  bool _showOverlay = false;
  Timer? _overlayTimer;

  @override
  void initState() {
    super.initState();
    _startOverlayTimer();
  }

  void _startOverlayTimer() {
    _overlayTimer?.cancel();
    _overlayTimer = Timer(Duration(seconds: 3), () {
      if (mounted) {
        setState(() {
          _showOverlay = false;
        });
      }
    });
  }

  void _toggleOverlay() {
    setState(() {
      _showOverlay = !_showOverlay;
    });
    _startOverlayTimer();
  }

  @override
  void dispose() {
    _overlayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggleOverlay,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Video background
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  // Video stream
                  RTCVideoView(
                    widget.remoteRenderer,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    mirror: false,
                  ),

                  // Black overlay when video is off
                  if (!widget.connection.videoEnabled)
                    Container(
                      color: Colors.black,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.videocam_off,
                              color: Colors.white54,
                              size: 50,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Camera Off',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                  // Gradient overlay at bottom
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 80,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            Colors.black.withOpacity(0.8),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // User info overlay
          Positioned(
            bottom: 12,
            left: 12,
            right: 12,
            child: AnimatedOpacity(
              duration: Duration(milliseconds: 300),
              opacity: _showOverlay ? 1.0 : 0.0,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // User name
                    Expanded(
                      child: Text(
                        widget.connection.name,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Status icons
                    Row(
                      children: [
                        // Microphone status
                        Container(
                          padding: EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.connection.audioEnabled
                                ? Colors.green.withOpacity(0.3)
                                : Colors.red.withOpacity(0.3),
                          ),
                          child: Icon(
                            widget.connection.audioEnabled
                                ? Icons.mic
                                : Icons.mic_off,
                            color: widget.connection.audioEnabled
                                ? Colors.green
                                : Colors.red,
                            size: 16,
                          ),
                        ),
                        SizedBox(width: 8),

                        // Camera status
                        Container(
                          padding: EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: widget.connection.videoEnabled
                                ? Colors.green.withOpacity(0.3)
                                : Colors.red.withOpacity(0.3),
                          ),
                          child: Icon(
                            widget.connection.videoEnabled
                                ? Icons.videocam
                                : Icons.videocam_off,
                            color: widget.connection.videoEnabled
                                ? Colors.green
                                : Colors.red,
                            size: 16,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Connection quality indicator (top right)
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.signal_cellular_alt,
                    color: Colors.green,
                    size: 14,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Good',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tap hint
          if (!_showOverlay)
            Positioned(
              bottom: 12,
              right: 12,
              child: Container(
                padding: EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black54,
                ),
                child: Icon(
                  Icons.info_outline,
                  color: Colors.white70,
                  size: 16,
                ),
              ),
            ),
        ],
      ),
    );
  }
}