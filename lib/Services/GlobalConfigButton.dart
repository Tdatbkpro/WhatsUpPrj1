// widgets/GlobalConfigButton.dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class GlobalConfigButton extends StatefulWidget {
  final VoidCallback onPressed;
  final Function(DragUpdateDetails)? onDragUpdate;
  
  const GlobalConfigButton({
    super.key,
    required this.onPressed,
    this.onDragUpdate,
  });

  @override
  State<GlobalConfigButton> createState() => _GlobalConfigButtonState();
}

class _GlobalConfigButtonState extends State<GlobalConfigButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;
  
  double _xPosition = 0;
  double _yPosition = 0;
  double _initialX = 0;
  double _initialY = 0;
  bool _isDragging = false;
  bool _isHovering = false;

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );
    
    _rotationAnimation = Tween<double>(begin: 0, end: 0.5).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Curves.easeInOut,
      ),
    );
  }

  void _onTapDown(TapDownDetails details) {
    _animationController.forward();
  }

  void _onTapUp(TapUpDetails details) {
    _animationController.reverse();
    widget.onPressed();
  }

  void _onTapCancel() {
    _animationController.reverse();
  }

  void _onPanStart(DragStartDetails details) {
    setState(() {
      _isDragging = true;
      _initialX = details.globalPosition.dx - _xPosition;
      _initialY = details.globalPosition.dy - _yPosition;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _xPosition = details.globalPosition.dx - _initialX;
      _yPosition = details.globalPosition.dy - _initialY;
    });
    widget.onDragUpdate?.call(details);
  }

  void _onPanEnd(DragEndDetails details) {
    setState(() {
      _isDragging = false;
      
      // Giới hạn vị trí trong màn hình
      final screenWidth = Get.width;
      final screenHeight = Get.height;
      
      if (_xPosition < 0) _xPosition = 0;
      if (_xPosition > screenWidth - 56) _xPosition = screenWidth - 56;
      if (_yPosition < 0) _yPosition = 0;
      if (_yPosition > screenHeight - 56) _yPosition = screenHeight - 56;
      
      // Snap về cạnh gần nhất
      if (_xPosition < screenWidth / 2) {
        _xPosition = 20;
      } else {
        _xPosition = screenWidth - 76;
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedPositioned(
      duration: _isDragging ? Duration.zero : const Duration(milliseconds: 200),
      left: _xPosition,
      top: _yPosition,
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: GestureDetector(
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 200),
            scale: _isHovering ? 1.1 : 1.0,
            child: GestureDetector(
              onTapDown: _onTapDown,
              onTapUp: _onTapUp,
              onTapCancel: _onTapCancel,
              child: AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _scaleAnimation.value,
                    child: Transform.rotate(
                      angle: _rotationAnimation.value,
                      child: child,
                    ),
                  );
                },
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.blue,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.blue.withOpacity(0.5),
                        blurRadius: 15,
                        spreadRadius: 2,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Colors.blueAccent, Colors.blue],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Icon(
                          Icons.settings,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      
                      // Ping animation khi mất kết nối
                      StreamBuilder<bool>(
                        stream: Stream.periodic(const Duration(seconds: 5), (_) => false),
                        builder: (context, snapshot) {
                          return Positioned(
                            right: 4,
                            top: 4,
                            child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.wifi_off,
                                  size: 6,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}