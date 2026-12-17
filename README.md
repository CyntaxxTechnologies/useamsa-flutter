# amsa_flutter

Add browser-based voice calls to your Flutter app with [Amsa](https://useamsa.com).

This package opens a webview to the Amsa call portal (`call.useamsa.com`), where the call logic runs, and gives you a small Dart API to start calls, end them, check availability, and listen for call events.

## Features

- Start a call with a single method call
- Receive callbacks when a call starts, ends, closes, or fails
- Check whether your business is available and the estimated wait time
- Pass caller details (name, email, custom metadata) to your agents

## Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  amsa_flutter: ^1.0.0
```

Then run:

```bash
flutter pub get
```

## Platform setup

Calls need microphone access, so you must configure both platforms in **your app**.

### Android

Add these permissions to `android/app/src/main/AndroidManifest.xml`, above the `<application>` tag:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>
```

### iOS

Add a microphone usage description to `ios/Runner/Info.plist`. Without it, iOS crashes the app when the microphone is requested.

```xml
<key>NSMicrophoneUsageDescription</key>
<string>Microphone access is needed to make calls.</string>
```

Then enable the microphone permission macro in `ios/Podfile`, inside `post_install`:

```ruby
post_install do |installer|
  installer.pods_project.targets.each do |target|
    flutter_additional_ios_build_settings(target)
    target.build_configurations.each do |config|
      config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= [
        '$(inherited)',
        'PERMISSION_MICROPHONE=1',
      ]
    end
  end
end
```

**Requirements:** iOS 15+ is recommended for in-app microphone permission handling. Calls must be tested on a **real device**, because simulators and some emulators have unreliable microphone input.

## Quick start

```dart
import 'package:amsa_flutter/amsa_flutter.dart';

final amsa = Amsa(publicKey: 'YOUR_PUBLIC_KEY');

ElevatedButton(
  onPressed: () async {
    await amsa.openCall(
      context,
      OpenCallParams(
        queueId: 12,
        callerName: 'Ada Lovelace',
        callerEmail: 'ada@example.com',
      ),
      CallEvents(
        onStart: (e) => debugPrint('Call ${e.callId} started'),
        onEnd: (e) => debugPrint('Call ended after ${e.durationSeconds}s'),
        onError: (e) => debugPrint('Error ${e.code.value}: ${e.message}'),
      ),
    );
  },
  child: const Text('Call support'),
);
```

> Your `publicKey` is safe to ship in your app. Never put a secret key in client code.

## API

### `Amsa`

```dart
final amsa = Amsa(publicKey: 'YOUR_PUBLIC_KEY');
```

| Member | Type | Description |
| --- | --- | --- |
| `isOpen` | `bool` | `true` while the call webview is open, `false` otherwise. |
| `openCall(context, params, events)` | `Future<void>` | Opens the webview and starts the call. |
| `closeCall()` | `Future<void>` | Ends the call and closes the webview. |
| `getAvailability()` | `Future<AvailabilityResult>` | Checks whether the business is available. |

### `openCall`

```dart
Future<void> openCall(
  BuildContext context,
  OpenCallParams params, [
  CallEvents? events,
]);
```

| Parameter | Type | Description |
| --- | --- | --- |
| `context` | `BuildContext` | Used to present the call webview. |
| `params` | `OpenCallParams` | Who is calling and which queue to join. |
| `events` | `CallEvents?` | Optional callbacks for call events. |

#### `OpenCallParams`

| Field | Type | Required | Description |
| --- | --- | --- | --- |
| `queueId` | `int` | Yes | The queue the call is routed to. |
| `callerEmail` | `String?` | No | The caller's email address. |
| `callerName` | `String?` | No | The caller's display name. |
| `callerMetadata` | `Map<dynamic, dynamic>?` | No | Any extra data you want attached to the caller. Must be JSON-encodable. |

### `closeCall`

Ends the active call and closes the webview.

```dart
await amsa.closeCall();
```

### `getAvailability`

Checks whether your business is currently available. Use it to decide whether to show a call button.

```dart
final availability = await amsa.getAvailability();

if (availability.isAvailable) {
  // Show the call button
} else {
  // Show an "unavailable" message
}
```

#### `AvailabilityResult`

| Field | Type | Description |
| --- | --- | --- |
| `isAvailable` | `bool` | Whether an agent can take the call. |
| `waitTimeInSeconds` | `int` | Estimated wait time in seconds. |

## Events

Pass a `CallEvents` object to `openCall` to react to what happens during a call. Every callback is optional.

```dart
CallEvents(
  onStart: (CallStartedEvent e) {},
  onEnd: (CallEndedEvent e) {},
  onClose: (CallCloseEvent e) {},
  onError: (CallErrorEvent e) {},
)
```

### `onStart` → `CallStartedEvent`

Fired when the call connects.

| Field | Type |
| --- | --- |
| `callId` | `int` |
| `callerId` | `int` |
| `queueId` | `int` |

### `onEnd` → `CallEndedEvent`

Fired when the call ends.

| Field | Type | Description |
| --- | --- | --- |
| `callId` | `int` | |
| `callerId` | `int` | |
| `agentId` | `int` | |
| `queueId` | `int` | |
| `durationSeconds` | `int` | Length of the call. |
| `endedBy` | `CallEndedEventStatus` | Who or what ended the call. |

`CallEndedEventStatus` values: `caller`, `agent`, `connectionLost`.

### `onClose` → `CallCloseEvent`

Fired when the call webview closes, whether or not a call took place.

| Field | Type |
| --- | --- |
| `callId` | `int?` |
| `callerId` | `int?` |
| `agentId` | `int?` |
| `queueId` | `int?` |
| `status` | `CallCloseEventStatus` |

`CallCloseEventStatus` values:

| Value | Meaning |
| --- | --- |
| `completed` | The call finished normally. |
| `abandoned` | The caller left before an agent answered. |
| `failed` | The call failed. |
| `dismissed` | The caller closed the screen. |
| `unavailable` | No agent was available. |

### `onError` → `CallErrorEvent`

Fired when something goes wrong.

| Field | Type |
| --- | --- |
| `callId` | `int?` |
| `callerId` | `int?` |
| `agentId` | `int?` |
| `queueId` | `int?` |
| `code` | `CallErrorEventStatus` |
| `message` | `String` |

`CallErrorEventStatus` values:

| Value | Meaning |
| --- | --- |
| `invalidKey` | The public key is invalid. |
| `originNotAllowed` | The app's origin isn't allowed for this key. |
| `unavailable` | The business is unavailable. |
| `connectionFailed` | The call could not be connected. |
| `network` | A network problem occurred. |
| `permissionNotGranted` | Microphone permission was denied. |
| `unknown` | An unexpected error occurred. |

Each status enum has a `value` property with the raw string (for example `CallErrorEventStatus.invalidKey.value == 'INVALID_KEY'`).

## Example: check availability, then call

```dart
class CallButton extends StatelessWidget {
  CallButton({super.key});

  final amsa = Amsa(publicKey: 'YOUR_PUBLIC_KEY');

  Future<void> _call(BuildContext context) async {
    final availability = await amsa.getAvailability();

    if (!availability.isAvailable) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No agents are available right now.')),
      );
      return;
    }

    if (!context.mounted) return;
    await amsa.openCall(
      context,
      OpenCallParams(queueId: 12),
      CallEvents(
        onError: (e) {
          if (e.code == CallErrorEventStatus.permissionNotGranted) {
            // Ask the user to enable the microphone in Settings
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () => _call(context),
      child: const Text('Call support'),
    );
  }
}
```

## Troubleshooting

- **No microphone prompt, or `permissionNotGranted`:** check the Android permissions, the iOS `NSMicrophoneUsageDescription`, and the Podfile macro above. Then confirm the user hasn't denied access in system settings.
- **`invalidKey`:** confirm the `publicKey` matches the one in your Amsa dashboard.
- **`originNotAllowed`:** the key isn't allowed for this app. Check your allowed origins in the Amsa dashboard.
- **No audio on a simulator or emulator:** test on a real device.
- **iOS build warning about Swift Package Manager:** the warning `flutter_inappwebview_ios does not support Swift Package Manager` comes from a dependency, not this package. It is safe to ignore for now.

## Support

- Website: [useamsa.com](https://useamsa.com)
- Issues: open an issue on the [GitHub repository](https://github.com/CyntaxxTechnologies/amsa_flutter/issues)

## License

See the [LICENSE](LICENSE) file.