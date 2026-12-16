class AmsaEvent {
  final String type;
  final Map<String, dynamic> payload;

  const AmsaEvent({
    required this.type,
    this.payload = const {},
  });

  factory AmsaEvent.fromJson(Map<String, dynamic> json) {
    return AmsaEvent(
      type: json['type'] as String,
      payload: json['payload'] is Map
          ? Map<String, dynamic>.from(json['payload'])
          : {},
    );
  }
}