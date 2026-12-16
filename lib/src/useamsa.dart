import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:useamsa_flutter/src/useamsa_models.dart';

import 'useamsa_webview.dart';
import 'useamsa_event.dart';

class Amsa extends ChangeNotifier {
  final String publicKey;

  final String callUrl = "https://call.useamsa.com";

  final StreamController<AmsaEvent> _eventController =
      StreamController<AmsaEvent>.broadcast();

  InAppWebViewController? _webViewController;

  bool _callOpen = false;
  bool _disposed = false;

  Amsa({required this.publicKey}) {
    if (publicKey.trim().isEmpty) {
      throw ArgumentError('A public key is required.');
    }
  }

  /// All events emitted by Amsa.
  Stream<AmsaEvent> get events => _eventController.stream;

  /// Called when a call starts.
  Stream<AmsaEvent> get onCallStarted =>
      events.where((event) => event.type == 'CALL_STARTED');

  /// Called when a call ends.
  Stream<AmsaEvent> get onCallEnded =>
      events.where((event) => event.type == 'CALL_ENDED');

  /// Called when an error occurs.
  Stream<AmsaEvent> get onError =>
      events.where((event) => event.type == 'CALL_ERROR');

  /// Starts a call and opens the full-screen calling interface.
  Future<void> openCall({
    required BuildContext context,
    required OpenCallParams params,
    CallEvents? events
  }) async {
    if (_disposed) {
      throw StateError('Amsa has been disposed.');
    }

    if (_callOpen) {
      throw StateError('A call is already open.');
    }

    if (!context.mounted) {
      throw StateError('Invalid BuildContext.');
    }

    _callOpen = true;

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => AmsaWebView(
            publicKey: publicKey,
            params: params,
            onEvent: _handleEvent,
            onClosed: () {
              _webViewController = null;
            },
          ),
        ),
      );
    } finally {
      _webViewController = null;
      _callOpen = false;
    }
  }

  /// Requests the website to end the active call.
  Future<void> endCall() async {
    final controller = _webViewController;

    if (!_callOpen || controller == null) {
      throw StateError('There is no active call.');
    }

    await controller.evaluateJavascript(
      source: '''
        window.dispatchEvent(
          new CustomEvent('useamsa:command', {
            detail: {
              type: 'END_CALL'
            }
          })
        );
      ''',
    );
  }

  void _handleEvent(AmsaEvent event) {
    if (_disposed || _eventController.isClosed) return;

    _eventController.add(event);
  }

  /// Releases SDK resources.
  @override
  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;

    await _eventController.close();

    super.dispose();
  }
}
