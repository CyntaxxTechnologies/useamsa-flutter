import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;

import 'package:useamsa_flutter/src/useamsa_models.dart';

import 'useamsa_webview.dart';

class Amsa extends ChangeNotifier {
  final String publicKey;
  final String callUrl = "https://call.useamsa.com";

  InAppWebViewController? _webViewController;

  bool _callOpen = false;
  bool _disposed = false;

  Amsa({required this.publicKey}) {
    if (publicKey.trim().isEmpty) {
      throw ArgumentError('A public key is required.');
    }
  }

  /// Starts a call and opens the full-screen calling interface.
  Future<void> openCall({
    required BuildContext context,
    required OpenCallParams params,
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

    _callOpen = true;

    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => AmsaWebView(
            publicKey: publicKey,
            params: params,
            events: events,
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

  /// Requests the website to end the active call.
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
