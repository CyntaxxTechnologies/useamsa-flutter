class AmsaConfig {
  String publicKey;

  AmsaConfig({required this.publicKey});
}

class OpenCallParams {
  /// The queue to call. Leave it out to let the caller choose.
  ///
  /// With only one queue, they go straight to it.
  int? queueId;
  String? callerEmail;
  String? callerName;
  Map<dynamic, dynamic>? callerMetadata;

  OpenCallParams({
    this.queueId,
    this.callerEmail,
    this.callerName,
    this.callerMetadata,
  });

  Map<String, dynamic> toJson() => {
    if (queueId != null) 'queueId': queueId,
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
      callId: (json['callId'] as num).toInt(),
      callerId: (json['callerId'] as num).toInt(),
      queueId: (json['queueId'] as num).toInt(),
    );
  }
}

enum CallEndedEventStatus {
  caller('CALLER'),
  agent('AGENT'),
  connectionLost('CONNECTION_LOST'),

  /// A value this version of the SDK does not know.
  unknown('UNKNOWN');

  final String value;
  const CallEndedEventStatus(this.value);

  /// Returns [unknown] for a missing or unrecognised value.
  static CallEndedEventStatus fromString(String? s) =>
      CallEndedEventStatus.values.firstWhere(
        (l) => l.value == s,
        orElse: () => CallEndedEventStatus.unknown,
      );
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
      callId: (json['callId'] as num).toInt(),
      callerId: (json['callerId'] as num).toInt(),
      agentId: (json['agentId'] as num).toInt(),
      queueId: (json['queueId'] as num).toInt(),
      durationSeconds: (json['durationSeconds'] as num).toInt(),
      endedBy: CallEndedEventStatus.fromString(json['endedBy'] as String?),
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

  /// Returns [unknown] for a missing or unrecognised value.
  static CallErrorEventStatus fromString(String? s) =>
      CallErrorEventStatus.values.firstWhere(
        (l) => l.value == s,
        orElse: () => CallErrorEventStatus.unknown,
      );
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
      callId: (json['callId'] as num?)?.toInt(),
      callerId: (json['callerId'] as num?)?.toInt(),
      agentId: (json['agentId'] as num?)?.toInt(),
      queueId: (json['queueId'] as num?)?.toInt(),
      code: CallErrorEventStatus.fromString(json['code'] as String?),
      message: json['message'] as String? ?? 'Something went wrong.',
    );
  }
}

enum CallCloseEventStatus {
  completed('COMPLETED'),
  abandoned('ABANDONED'),
  failed('FAILED'),
  dismissed('DISMISSED'),
  unavailable('UNAVAILABLE'),

  /// A value this version of the SDK does not know.
  unknown('UNKNOWN');

  final String value;
  const CallCloseEventStatus(this.value);

  /// Returns [unknown] for a missing or unrecognised value.
  static CallCloseEventStatus fromString(String? s) =>
      CallCloseEventStatus.values.firstWhere(
        (l) => l.value == s,
        orElse: () => CallCloseEventStatus.unknown,
      );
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
      callId: (json['callId'] as num?)?.toInt(),
      callerId: (json['callerId'] as num?)?.toInt(),
      agentId: (json['agentId'] as num?)?.toInt(),
      queueId: (json['queueId'] as num?)?.toInt(),
      status: CallCloseEventStatus.fromString(json['status'] as String?),
    );
  }
}

class AvailabilityResult {
  /// Whether the business is open for calls.
  bool isAvailable;

  /// The usual wait, rounded to a whole second.
  int waitTimeInSeconds;

  AvailabilityResult({
    required this.isAvailable,
    required this.waitTimeInSeconds,
  });

  /// Reads the server's reply: `{ data: { isOpen, waitTimeInSeconds } }`.
  factory AvailabilityResult.fromJson(Map<String, dynamic> json) {
    final data = json['data'];

    if (data is! Map || data['isOpen'] is! bool) {
      throw const FormatException('Unexpected availability reply from AMSA.');
    }

    return AvailabilityResult(
      isAvailable: data['isOpen'] as bool,
      waitTimeInSeconds: (data['waitTimeInSeconds'] as num? ?? 0).round(),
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
