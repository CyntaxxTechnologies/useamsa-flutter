import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:useamsa_flutter/useamsa_flutter.dart';

void main() {
  group('messages from the call page', () {
    test('a close without any ids is read', () {
      final event = CallCloseEvent.fromJson({'status': 'ABANDONED'});

      expect(event.status, CallCloseEventStatus.abandoned);
      expect(event.callId, isNull);
      expect(event.callerId, isNull);
      expect(event.agentId, isNull);
      expect(event.queueId, isNull);
    });

    test('a close keeps the ids it has', () {
      final event = CallCloseEvent.fromJson({
        'callId': 7,
        'callerId': 8,
        'queueId': 9,
        'status': 'ABANDONED',
      });

      expect(event.callId, 7);
      expect(event.callerId, 8);
      expect(event.agentId, isNull);
      expect(event.queueId, 9);
    });

    test('an error without ids or a message is read', () {
      final event = CallErrorEvent.fromJson({'code': 'NETWORK'});

      expect(event.code, CallErrorEventStatus.network);
      expect(event.callId, isNull);
      expect(event.agentId, isNull);
      expect(event.message, isNotEmpty);
    });

    test('unknown and missing values become unknown', () {
      for (final value in ['SOMETHING_NEW', null]) {
        expect(
          CallCloseEventStatus.fromString(value),
          CallCloseEventStatus.unknown,
        );
        expect(
          CallErrorEventStatus.fromString(value),
          CallErrorEventStatus.unknown,
        );
        expect(
          CallEndedEventStatus.fromString(value),
          CallEndedEventStatus.unknown,
        );
      }
    });
  });

  group('getAvailability', () {
    Future<AvailabilityResult> check(Object? reply, {int status = 200}) {
      return http.runWithClient(
        () => Amsa(publicKey: 'pk_test').getAvailability(),
        () => MockClient((request) async {
          expect(request.url.path, '/api/v1/business/availability');
          expect(request.headers['Authorization'], 'Bearer pk_test');
          return http.Response(jsonEncode(reply), status);
        }),
      );
    }

    test('reads isOpen from data and rounds the wait', () async {
      final result = await check({
        'data': {'isOpen': true, 'waitTimeInSeconds': 42.6},
      });

      expect(result.isAvailable, isTrue);
      expect(result.waitTimeInSeconds, 43);
    });

    test('reads a closed business with no wait yet', () async {
      final result = await check({
        'data': {'isOpen': false, 'waitTimeInSeconds': null},
      });

      expect(result.isAvailable, isFalse);
      expect(result.waitTimeInSeconds, 0);
    });

    test('an unexpected reply is an error, not "closed"', () {
      expect(check({'data': null}), throwsFormatException);
    });

    test('a refused request is an error', () {
      expect(check({'error': 'Invalid key'}, status: 401), throwsException);
    });
  });

  group('call screen', () {
    const permissions = MethodChannel(
      'flutter.baseflow.com/permissions/methods',
    );
    const microphone = 7;

    late _FakeWebViewPlatform webView;
    late Amsa amsa;
    late List<String> log;
    late int permissionRequests;
    late bool allowMicrophone;

    setUp(() {
      webView = _FakeWebViewPlatform();
      InAppWebViewPlatform.instance = webView;
      amsa = Amsa(publicKey: 'pk_test');
      log = [];
      permissionRequests = 0;
      allowMicrophone = true;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(permissions, (call) async {
            expect(call.method, 'requestPermissions');
            expect(call.arguments, [microphone]);
            permissionRequests++;
            return {microphone: allowMicrophone ? 1 : 0};
          });
    });

    tearDown(() => debugDefaultTargetPlatformOverride = null);

    /// Opens the call screen from a page of the app.
    Future<void> open(
      WidgetTester tester, {
      CallEvents? events,
      OpenCallParams? params,
    }) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('App home'))),
      );
      amsa
          .openCall(
            context: tester.element(find.text('App home')),
            params: params,
            events:
                events ??
                CallEvents(
                  onClose: (e) => log.add('close ${e.status.value}'),
                  onError: (e) => log.add('error ${e.code.value}'),
                ),
          )
          .then((_) => log.add('done'));
      await settle(tester);
    }

    /// What the call page is told when it says it is ready.
    Future<Map<String, dynamic>> sentParams(WidgetTester tester) async {
      webView.send('ready', {});
      await settle(tester);
      final data = RegExp(
        r'data: (\{.*\}),\n',
      ).firstMatch(webView.scripts.single)!;
      return jsonDecode(data.group(1)!)['payload']['params'];
    }

    testWidgets('names the queue when the app does', (tester) async {
      await open(tester, params: OpenCallParams(queueId: 12));
      expect((await sentParams(tester))['queueId'], 12);
    });

    testWidgets('names no queue when the app leaves it out', (tester) async {
      await open(tester, params: OpenCallParams(callerName: 'Ada'));
      final params = await sentParams(tester);
      expect(params.containsKey('queueId'), isFalse);
      expect(params['callerName'], 'Ada');
    });

    testWidgets('opens without any params', (tester) async {
      await open(tester);
      expect((await sentParams(tester)).containsKey('queueId'), isFalse);
    });

    testWidgets('closes when the caller leaves before an answer', (
      tester,
    ) async {
      await open(tester);
      expect(find.byKey(_callPage), findsOneWidget);

      webView.send('call:close', {'status': 'ABANDONED'});
      await settle(tester);

      expect(find.byKey(_callPage), findsNothing);
      expect(find.text('App home'), findsOneWidget);
      expect(log, ['close ABANDONED', 'done']);
    });

    testWidgets('closes once when an error is followed by a close', (
      tester,
    ) async {
      await open(tester);

      webView.send('call:error', {'code': 'SOMETHING_NEW'});
      webView.send('call:close', {'status': 'FAILED'});
      await settle(tester);

      expect(find.text('App home'), findsOneWidget);
      expect(log, ['error UNKNOWN', 'done']);
    });

    testWidgets('closes even if the app callback throws', (tester) async {
      await open(
        tester,
        events: CallEvents(onClose: (_) => throw StateError('app bug')),
      );

      webView.send('call:close', {'status': 'COMPLETED'});
      await settle(tester);

      expect(find.byKey(_callPage), findsNothing);
    });

    testWidgets('endCall closes the screen and a new call can start', (
      tester,
    ) async {
      await open(tester);

      await amsa.endCall();
      await settle(tester);

      expect(find.byKey(_callPage), findsNothing);
      expect(find.text('App home'), findsOneWidget);
      expect(log, ['close DISMISSED', 'done']);
      expect(amsa.endCall(), throwsStateError);

      await open(tester);
      expect(find.byKey(_callPage), findsOneWidget);
    });

    testWidgets('endCall leaves a page opened above the call alone', (
      tester,
    ) async {
      await open(tester);
      showDialog<void>(
        context: tester.element(find.byKey(_callPage)),
        builder: (_) => const Text('App dialog'),
      );
      await settle(tester);

      await amsa.endCall();
      await settle(tester);

      expect(find.byKey(_callPage), findsNothing);
      expect(find.text('App dialog'), findsOneWidget);
      expect(log, ['close DISMISSED', 'done']);
    });

    testWidgets('the back button reports a dismissed call', (tester) async {
      await open(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(find.byKey(_callPage), findsNothing);
      expect(log, ['close DISMISSED', 'done']);
    });

    testWidgets('Android: a refused microphone opens no call', (tester) async {
      allowMicrophone = false;
      await open(tester);

      expect(permissionRequests, 1);
      expect(find.byKey(_callPage), findsNothing);
      expect(log, ['error PERMISSION_NOT_GRANTED', 'done']);

      allowMicrophone = true;
      await open(tester);
      expect(find.byKey(_callPage), findsOneWidget);
    });

    testWidgets('iOS: the system asks, not the SDK', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(tester);

      expect(permissionRequests, 0);
      expect(find.byKey(_callPage), findsOneWidget);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}

const _callPage = Key('call page');

/// The loading spinner never stops, so pumpAndSettle cannot be used.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Stands in for the native web view, so tests can send what the page sends.
class _FakeWebViewPlatform extends InAppWebViewPlatform {
  late JavaScriptHandlerCallback _handler;

  /// What was run inside the page.
  final List<String> scripts = [];

  void send(String type, Map<String, dynamic> payload) {
    _handler([
      jsonEncode({'source': 'amsa-connect', 'type': type, 'payload': payload}),
    ]);
  }

  @override
  PlatformInAppWebViewWidget createPlatformInAppWebViewWidget(
    PlatformInAppWebViewWidgetCreationParams params,
  ) => _FakeWebViewWidget(params, this);
}

class _FakeWebViewWidget extends PlatformInAppWebViewWidget {
  _FakeWebViewWidget(super.params, this._platform) : super.implementation();

  final _FakeWebViewPlatform _platform;

  @override
  Widget build(BuildContext context) => _FakeWebView(
    onCreated: () {
      final controller = _FakeController(_platform);
      params.onWebViewCreated?.call(
        params.controllerFromPlatform?.call(controller) ?? controller,
      );
    },
  );

  @override
  T controllerFromPlatform<T>(PlatformInAppWebViewController controller) =>
      params.controllerFromPlatform!(controller) as T;

  @override
  void dispose() {}
}

class _FakeWebView extends StatefulWidget {
  const _FakeWebView({required this.onCreated});

  final VoidCallback onCreated;

  @override
  State<_FakeWebView> createState() => _FakeWebViewState();
}

class _FakeWebViewState extends State<_FakeWebView> {
  @override
  void initState() {
    super.initState();
    widget.onCreated();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand(key: _callPage);
}

class _FakeController extends PlatformInAppWebViewController {
  _FakeController(this._platform)
    : super.implementation(
        const PlatformInAppWebViewControllerCreationParams(id: 0),
      );

  final _FakeWebViewPlatform _platform;

  @override
  void addJavaScriptHandler({
    required String handlerName,
    required Function callback,
  }) => _platform._handler = callback as JavaScriptHandlerCallback;

  @override
  Future<dynamic> evaluateJavascript({
    required String source,
    ContentWorld? contentWorld,
  }) async => _platform.scripts.add(source);
}
