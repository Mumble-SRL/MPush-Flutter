## 2.3.0

* Android: `MPushFirebaseMessagingService` is open, so apps can subclass it to handle pushes from other providers
* Android: `firebase-messaging` is exposed as an `api` dependency, for those subclasses
* Added `MPush.currentToken()`, returning the Android push token without asking for the notification permission
* Added an opt-in verbose logging toggle (`MPush.isLogEnabled`)

## 2.2.1

* Fixed iOS build failure caused by a mismatch between the Swift plugin class name and the `pluginClass` declared in `pubspec.yaml`

## 2.2.0

* Added Swift Package Manager support for iOS, alongside the existing CocoaPods support
* Adopted the iOS UIScene lifecycle
* Raised the minimum iOS deployment target to 15.0

## 1.1.8

* Updated dependencies for Flutter 3.38.0
