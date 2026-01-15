// services/CallStateManager.dart
import 'package:get/get.dart';

class CallStateManager extends GetxController {
  static final CallStateManager _instance = CallStateManager._internal();
  factory CallStateManager() => _instance;
  CallStateManager._internal();

  final RxString _callStatus = 'idle'.obs;
  final RxString _callId = ''.obs;
  final RxString _targetUserId = ''.obs;
  final RxBool _isInCall = false.obs;

  RxString get callStatus => _callStatus;
  String get callId => _callId.value;
  String get targetUserId => _targetUserId.value;
  bool get isInCall => _isInCall.value;

  void setCallState(String callId, String targetUserId, String status) {
    _callId.value = callId;
    _targetUserId.value = targetUserId;
    _callStatus.value = status;
    _isInCall.value = status != 'idle' && status != 'ended';
    
    print('📞 Call State Updated: $status (Call: $callId, Target: $targetUserId)');
  }

  void resetCallState() {
    _callId.value = '';
    _targetUserId.value = '';
    _callStatus.value = 'idle';
    _isInCall.value = false;
    print('🔄 Call state reset');
  }

  void updateCallStatus(String status) {
    _callStatus.value = status;
    print('🔄 Call status updated: $status');
  }
}