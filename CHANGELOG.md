## 1.0.0

* Initial release of `useamsa_flutter`.
* Added WebView integration for loading and displaying the target webpage on Android and iOS.

## 1.0.1

* Implemented getAvailability method.
* Updated GetAvailabilityResult to reflect server changes.

## 1.0.2

* Updated README.md

## 1.1.0

* Fixed the call screen staying open when a caller leaves before being answered, or after an error with no call ids.
* Fixed `getAvailability`, which failed on every reply from the server.
* Fixed `endCall`, which always failed. It now closes the call screen, which ends the call.
* Android: the microphone is now requested before the call opens. If it is refused, `onError` receives `permissionNotGranted` and no call opens.
* `onClose` is now also called, with `dismissed`, when the call screen is closed with the back button or `endCall`.
* Added an `unknown` value to `CallEndedEventStatus` and `CallCloseEventStatus`, used for values this version does not know. If you `switch` over them, add a case for it.
* Closing the call screen no longer closes a page of your app by mistake.
* Corrected the README: package name, `openCall` arguments, and `endCall`.

## 1.2.0

* `queueId` is now optional. Leave it out and callers choose a queue, or go straight to the only one. Calls that name a queue work as before.
* `params` is now optional in `openCall`.
* `OpenCallParams.queueId` is now `int?`. If your code reads it back, allow for null.
