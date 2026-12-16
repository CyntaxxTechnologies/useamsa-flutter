import 'dart:collection';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:useamsa_flutter/src/useamsa_models.dart';

const String amsaConnectUrl = 'https://call.useamsa.com';
const String amsaSourceConnection = 'amsa-connect';
const String amsaSourceSdk = 'useamsa_flutter';
const String amsaVersion = '1.0.0';

class AmsaWebView extends StatefulWidget {
  final String publicKey;
  final OpenCallParams params;
  final CallEvents events;
  final VoidCallback onClosed;

  const AmsaWebView({
    super.key,
    required this.publicKey,
    required this.params,
    required this.onClosed,
    required this.events
  });

  @override
  State<AmsaWebView> createState() => _AmsaWebViewState();
}

class _AmsaWebViewState extends State<AmsaWebView> {
  InAppWebViewController? controller;

  bool isLoading = true;

  // JavaScript injected before the website's scripts execute.
  final List<UserScript> initialScripts = [
    UserScript(
      injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
      source: '''
        (function() {
          if (window.__amsaBridgeInstalled) return;

          window.__amsaBridgeInstalled = true;

          const originalPostMessage = window.parent.postMessage.bind(
            window.parent
          );

          window.parent.postMessage = function(data, targetOrigin) {
            if (window.flutter_inappwebview) {
              window.flutter_inappwebview.callHandler(
                'Amsa',
                JSON.stringify(data)
              );
            }

            originalPostMessage(data, '*');
          };
        })();
      ''',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111827),
      body: SafeArea(
        child: Stack(
          children: [
            InAppWebView(
              initialUrlRequest: URLRequest(url: WebUri(amsaConnectUrl)),

              initialUserScripts: UnmodifiableListView(initialScripts),

              initialSettings: InAppWebViewSettings(
                javaScriptEnabled: true,
                domStorageEnabled: true,
                mediaPlaybackRequiresUserGesture: false,
                allowsInlineMediaPlayback: true,
                useShouldOverrideUrlLoading: true,
                supportZoom: false,
              ),

              onWebViewCreated: (webController) {
                controller = webController;

                webController.addJavaScriptHandler(
                  handlerName: 'Amsa',
                  callback: (arguments) {
                    if (arguments.isEmpty) return null;

                    _handleMessage(arguments.first.toString());

                    return null;
                  },
                );
              },

              onLoadStart: (webController, url) {
                setState(() => isLoading = true);
              },

              onLoadStop: (webController, url) {
                setState(() => isLoading = false);
              },

              onPermissionRequest: (controller, request) async {
                return PermissionResponse(
                  resources: request.resources,
                  action: PermissionResponseAction.GRANT,
                );
              },

              shouldOverrideUrlLoading: (controller, action) async {
                final uri = action.request.url;

                if (uri == null) {
                  return NavigationActionPolicy.CANCEL;
                }

                // Only allow Amsa's calling domain.
                if (uri.host == 'call.useamsa.com' && uri.scheme == 'https') {
                  return NavigationActionPolicy.ALLOW;
                }

                return NavigationActionPolicy.CANCEL;
              },
            ),

            if (isLoading) const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }

  void onStart(CallStartedEvent payload) {
      widget.events.onStart?.call(payload);
  }

  void onEnd(CallEndedEvent payload) {
      widget.events.onEnd?.call(payload);
  }

  void onClose(CallCloseEvent payload) {
      widget.events.onClose?.call(payload);
      _close();
  }

  void onError(CallErrorEvent payload) {
      widget.events.onError?.call(payload);
      _close();
  }

  void _handleMessage(String rawMessage) {
    try {
      final message = jsonDecode(rawMessage);

      if (message is! Map<String, dynamic>) return;
      if (message['source'] != amsaSourceConnection) return;

      switch (message['type']) {
        case 'ready':
          _sendInitMessage();
          break;

        case 'call:start':
          final data = Map<String, dynamic>.from(message['payload'] ?? {});
          final event = CallStartedEvent.fromJson(data);
          onStart(event);
          break;

        case 'call:end':
          final data = Map<String, dynamic>.from(message['payload'] ?? {});
          final event = CallEndedEvent.fromJson(data);
          onEnd(event);
          break;

        case 'call:error':
          final data = Map<String, dynamic>.from(message['payload'] ?? {});
          final event = CallErrorEvent.fromJson(data);
          onError(event);
          break;

        case 'call:close':
          final data = Map<String, dynamic>.from(message['payload'] ?? {});
          final event = CallCloseEvent.fromJson(data);
          onClose(event);
          break;
      }
    } catch (e) {
      debugPrint('Amsa bridge error: $e');
    }
  }

  Future<void> _sendInitMessage() async {
    final payload = {
      'source': amsaSourceSdk,
      'type': 'init',
      'payload': {
        'publicKey': widget.publicKey,
        'params': widget.params.toJson(),
        'sdkVersion': amsaVersion,
      },
    };

    await controller?.evaluateJavascript(
      source:
          '''
        window.dispatchEvent(
          new MessageEvent('message', {
            data: ${jsonEncode(payload)},
            origin: window.location.origin,
            source: window.parent
          })
        );
      ''',
    );
  }

  void _close() {
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    widget.onClosed();
    super.dispose();
  }
}
