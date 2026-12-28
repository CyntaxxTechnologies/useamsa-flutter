import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import 'package:useamsa_flutter/src/useamsa_models.dart';

import 'useamsa_webview.dart';

class Amsa extends ChangeNotifier {
  final String publicKey;
  final String callUrl = "https://call.useamsa.com";

  Route<void>? _callRoute;

  bool _callOpen = false;
  bool _endRequested = false;
  bool _disposed = false;

  Amsa({required this.publicKey}) {
    if (publicKey.trim().isEmpty) {
      throw ArgumentError('A public key is required.');
    }
  }

  /// Starts a call and opens the full-screen calling interface.
  ///
  /// On Android this first asks for the microphone. If the person refuses,
  /// [CallEvents.onError] receives [CallErrorEventStatus.permissionNotGranted]
  /// and no call is opened.
  ///
  /// Without a [OpenCallParams.queueId] in [params], a business with several
  /// queues lets the caller choose one.
  ///
  /// Completes when the call screen has closed.
  Future<void> openCall({
    required BuildContext context,
    OpenCallParams? params,
    required CallEvents events,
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

    final navigator = Navigator.of(context);

    _callOpen = true;
    _endRequested = false;

    // The app hears once why the screen closed, however it was closed.
    var closeReported = false;

    void reportClose(CallCloseEvent payload) {
      if (closeReported) return;
      closeReported = true;
      events.onClose?.call(payload);
    }

    void reportError(CallErrorEvent payload) {
      if (closeReported) return;
      closeReported = true;
      events.onError?.call(payload);
    }

    try {
      if (!await _microphoneAllowed()) {
        reportError(
          CallErrorEvent(
            code: CallErrorEventStatus.permissionNotGranted,
            message: 'Microphone permission is required.',
          ),
        );
        return;
      }

      // The app may have ended the call or gone away during the prompt.
      if (!_endRequested && !_disposed && navigator.mounted) {
        final route = MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => AmsaWebView(
            publicKey: publicKey,
            params: params ?? OpenCallParams(),
            events: CallEvents(
              onStart: events.onStart,
              onEnd: events.onEnd,
              onClose: reportClose,
              onError: reportError,
            ),
            onClosed: _closeScreen,
          ),
        );

        _callRoute = route;
        await navigator.push<void>(route);
      }

      // Closed with the back button or endCall, so the page reported nothing.
      reportClose(CallCloseEvent(status: CallCloseEventStatus.dismissed));
    } finally {
      _callRoute = null;
      _callOpen = false;
    }
  }

  /// Ends the call and closes the call screen.
  ///
  /// Closing the screen disconnects the caller, and the server then ends the
  /// call. [CallEvents.onClose] receives [CallCloseEventStatus.dismissed].
  ///
  /// Throws a [StateError] if no call is open.
  Future<void> endCall() async {
    if (!_callOpen) {
      throw StateError('There is no active call.');
    }

    _endRequested = true;
    _closeScreen();
  }

  /// Closes the call screen only, never a page the app has opened around it.
  void _closeScreen() {
    final route = _callRoute;
    final navigator = route?.navigator;

    if (route == null || navigator == null || !route.isActive) return;

    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  /// Android web views cannot ask for the microphone themselves. On iOS the
  /// system asks when the call page first uses it.
  Future<bool> _microphoneAllowed() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return true;

    return (await Permission.microphone.request()).isGranted;
  }

  /// Checks whether the business is open for calls, and the usual wait.
  Future<AvailabilityResult> getAvailability() async {
    final url = Uri.parse(
      'https://cloud.useamsa.com/api/v1/business/availability',
    );

    try {
      final response = await http
          .get(
            url,
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $publicKey',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body) as Map<String, dynamic>;
        return AvailabilityResult.fromJson(decoded);
      } else {
        throw Exception(
          'AMSA API Error (${response.statusCode}): ${response.body}',
        );
      }
    } on TimeoutException {
      throw Exception('Request to AMSA timed out after 15 seconds.');
    } on http.ClientException catch (e) {
      throw Exception('Network error while contacting AMSA: ${e.message}');
    }
  }

  /// Releases SDK resources.
  @override
  Future<void> dispose() async {
    if (_disposed) return;

    _disposed = true;
    super.dispose();
  }
}
