class AmsaConfig {
  String publicKey;

  AmsaConfig({required this.publicKey});
}

class OpenCallParams {
  int queueId;
  String? callerEmail;
  String? callerName;
  Map<dynamic, dynamic>? callerMetadata;

  OpenCallParams({
    required this.queueId,
    this.callerEmail,
    this.callerName,
    this.callerMetadata,
  });

  Map<String, dynamic> toJson() => {
    'queueId': queueId,
    'callerEmail': callerEmail,
    'callerName': callerName,
    'callerMetadata': callerMetadata,
  };
}

class CallEvents {
  final void Function(CallStartedEvent payload)? onStart;
  final void Function(CallEndedEvent payload)? onEnd;
  final void Function(CallCloseEvent payload)? onClose;
  final void Function(CallErrorEvent payload)? onError;

  const CallEvents({this.onStart, this.onEnd, this.onClose, this.onError});
}

class CallStartedEvent {
  int callId;
  int callerId;
  int queueId;

  CallStartedEvent({
    required this.callId,
    required this.callerId,
    required this.queueId,
  });

  factory CallStartedEvent.fromJson(Map<String, dynamic> json) {
    return CallStartedEvent(
      callId: json['callId'] as int,
      callerId: json['callerId'] as int,
      queueId: json['queueId'] as int,
    );
  }
}

enum CallEndedEventStatus {
  caller('CALLER'),
  agent('AGENT'),
  connectionLost('CONNECTION_LOST');

  final String value;
  const CallEndedEventStatus(this.value);

  static CallEndedEventStatus fromString(String s) =>
      CallEndedEventStatus.values.firstWhere((l) => l.value == s);
}

class CallEndedEvent {
  int callId;
  int callerId;
  int agentId;
  int queueId;
  int durationSeconds;
  final CallEndedEventStatus endedBy;

  CallEndedEvent({
    required this.callId,
    required this.callerId,
    required this.agentId,
    required this.queueId,
    required this.durationSeconds,
    required this.endedBy,
  });

  factory CallEndedEvent.fromJson(Map<String, dynamic> json) {
    return CallEndedEvent(
      callId: json['callId'] as int,
      callerId: json['callerId'] as int,
      agentId: json['agentId'] as int,
      queueId: json['queueId'] as int,
      durationSeconds: json['durationSeconds'] as int,
      endedBy: CallEndedEventStatus.fromString(json['endedBy'] as String),
    );
  }
}

enum CallErrorEventStatus {
  invalidKey('INVALID_KEY'),
  originNotAllowed('ORIGIN_NOT_ALLOWED'),
  unavailable('UNAVAILABLE'),
  connectionFailed('CONNECTION_FAILED'),
  network('NETWORK'),
  permissionNotGranted('PERMISSION_NOT_GRANTED'),
  unknown('UNKNOWN');

  final String value;
  const CallErrorEventStatus(this.value);

  static CallErrorEventStatus fromString(String s) =>
      CallErrorEventStatus.values.firstWhere((l) => l.value == s);
}

class CallErrorEvent {
  int? callId;
  int? callerId;
  int? agentId;
  int? queueId;
  final CallErrorEventStatus code;
  String message;

  CallErrorEvent({
    this.callId,
    this.callerId,
    this.agentId,
    this.queueId,
    required this.code,
    required this.message,
  });

  factory CallErrorEvent.fromJson(Map<String, dynamic> json) {
    return CallErrorEvent(
      callId: json['callId'] as int,
      callerId: json['callerId'] as int,
      agentId: json['agentId'] as int,
      queueId: json['queueId'] as int,
      code: CallErrorEventStatus.fromString(json['code'] as String),
      message: json['message'] as String,
    );
  }
}

enum CallCloseEventStatus {
  completed('COMPLETED'),
  abandoned('ABANDONED'),
  failed('FAILED'),
  dismissed('DISMISSED'),
  unavailable('UNAVAILABLE');

  final String value;
  const CallCloseEventStatus(this.value);

  static CallCloseEventStatus fromString(String s) =>
      CallCloseEventStatus.values.firstWhere((l) => l.value == s);
}

class CallCloseEvent {
  int? callId;
  int? callerId;
  int? agentId;
  int? queueId;
  final CallCloseEventStatus status;

  CallCloseEvent({
    this.callId,
    this.callerId,
    this.agentId,
    this.queueId,
    required this.status,
  });

  factory CallCloseEvent.fromJson(Map<String, dynamic> json) {
    return CallCloseEvent(
      callId: json['callId'] as int,
      callerId: json['callerId'] as int,
      agentId: json['agentId'] as int,
      queueId: json['queueId'] as int,
      status: CallCloseEventStatus.fromString(json['status'] as String),
    );
  }
}

class AvailabilityResult {
  bool isAvailable;
  int waitTimeInSeconds;

  AvailabilityResult({
    required this.isAvailable,
    required this.waitTimeInSeconds,
  });

  factory AvailabilityResult.fromJson(Map<String, dynamic> json) {
    return AvailabilityResult(
      isAvailable: json['isAvailable'] as bool,
      waitTimeInSeconds: json['waitTimeInSeconds'] as int,
    );
  }
}

class AmsaContextValue {
  bool isOpen;
  final Future<void> Function(OpenCallParams params, [CallEvents? events])
  openCall;
  final Future<void> Function() closeCall;
  final Future<AvailabilityResult> Function() getAvailability;

  AmsaContextValue({
    required this.isOpen,
    required this.openCall,
    required this.closeCall,
    required this.getAvailability,
  });
}
