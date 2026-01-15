import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';

class ControlMeetingPanel extends StatelessWidget {
  final bool? videoEnabled;
  final bool? audioEnabled;
  final bool? isConnectionFailed;
  final VoidCallback? onToggleAudio;
  final VoidCallback? onToggleVideo;
  final VoidCallback? onSwitchCamera;
  final VoidCallback? onMeetingEnd;
  final bool? isSwitchingCamera;

  const ControlMeetingPanel({
    Key? key,
    this.videoEnabled,
    this.audioEnabled,
    this.isConnectionFailed,
    this.onToggleAudio,
    this.onToggleVideo,
    this.onSwitchCamera,
    this.onMeetingEnd,
    this.isSwitchingCamera,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: 20,
        bottom: MediaQuery.of(context).padding.bottom > 0 
            ? MediaQuery.of(context).padding.bottom + 20 
            : 20, // Thêm padding cho bottom safe area
        left: 16,
        right: 16,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.7),
            Colors.black,
          ],
        ),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(25),
          topRight: Radius.circular(25),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.5),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min, // Quan trọng: Giới hạn chiều cao
        children: [
          if (isConnectionFailed == true)
            _buildReconnectButton()
          else
            _buildControlButtons(),
        ],
      ),
    );
  }


  Widget _buildReconnectButton() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: onSwitchCamera,
        icon: Icon(Icons.refresh, color: Colors.white),
        label: Text(
          'Reconnect',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.red,
          padding: EdgeInsets.symmetric(horizontal: 30, vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          elevation: 5,
        ),
      ),
    );
  }

  Widget _buildControlButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Microphone button
        _buildControlButton(
          icon: audioEnabled == true ? Icons.mic : Icons.mic_off,
          label: audioEnabled == true ? 'Mute' : 'Unmute',
          color: audioEnabled == true ? Colors.white : Colors.red,
          onPressed: onToggleAudio,
          isActive: audioEnabled == true,
        ),

        // Camera button
        _buildControlButton(
          icon: videoEnabled == true ? Icons.videocam : Icons.videocam_off,
          label: videoEnabled == true ? 'Stop Video' : 'Start Video',
          color: videoEnabled == true ? Colors.white : Colors.red,
          onPressed: onToggleVideo,
          isActive: videoEnabled == true,
        ),

        // Reconnect button
        _buildControlButton(
          icon: Icons.flip_camera_ios_outlined,
          label: 'Flip Camera',
          color: Colors.white,
          onPressed: onSwitchCamera,
          isDisabled:  isSwitchingCamera == true,
        ),

        // End call button
        Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Colors.red, Colors.redAccent],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.red.withOpacity(0.3),
                blurRadius: 10,
                spreadRadius: 2,
              ),
            ],
          ),
          child: IconButton(
            onPressed: onMeetingEnd,
            icon: Icon(Icons.call_end, color: Colors.white),
            iconSize: 28,
            padding: EdgeInsets.all(15),
            tooltip: 'End Call',
          ),
        ),
      ],
    );
  }

 Widget _buildControlButton({
  required IconData icon,
  required String label,
  required Color color,
  required VoidCallback? onPressed,
  bool isActive = true,
  bool isDisabled = false, // Thêm parameter mới
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withOpacity(isDisabled ? 0.05 : 0.1),
          border: Border.all(
            color: isActive && !isDisabled ? color.withOpacity(0.3) : Colors.transparent,
            width: 2,
          ),
        ),
        child: IconButton(
          onPressed: isDisabled ? null : onPressed,
          icon: Icon(icon, color: isDisabled ? Colors.grey : color),
          iconSize: 24,
          padding: EdgeInsets.all(12),
          tooltip: isDisabled ? 'Switching...' : label,
        ),
      ),
      SizedBox(height: 4),
      Text(
        label,
        style: TextStyle(
          color: isDisabled ? Colors.grey : Colors.white70,
          fontSize: 12,
        ),
      ),
    ],
  );
}
}