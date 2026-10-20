# Firebase Setup Guide

The app uses Firebase project `invoice-generator-334e5` for sign-in, data sync
and file storage. The generated Firebase config files (`lib/firebase_options.dart`,
`android/app/google-services.json`, `firebase.json`) are **gitignored**, so every
clone runs `flutterfire configure` once.

## 1. Install the CLIs

```bash
npm install -g firebase-tools
```

```bash
firebase login
```

```bash
dart pub global activate flutterfire_cli
```

## 2. Generate the config

```bash
flutterfire configure --project=invoice-generator-334e5 --platforms=android,ios,macos,web,windows
```

This writes `lib/firebase_options.dart`, `android/app/google-services.json` and
`firebase.json`. Linux is not offered: Firebase has no Linux SDK.

## 3. Firebase console

1. **Authentication → Sign-in method:** enable Email/Password and Google.
2. **Firestore Database** and **Storage:** create both (any location).

## 4. Platform notes

| Platform | What to do |
|---|---|
| Android | For Google sign-in, add the SHA-1 and SHA-256 fingerprints (`cd android` then `./gradlew signingReport`) under Project settings → your Android app, then run `flutterfire configure` again so `google-services.json` includes the OAuth clients. |
| iOS / macOS | For Google sign-in, add `GIDClientID` and the reversed client ID URL scheme to `ios/Runner/Info.plist` and `macos/Runner/Info.plist` (see the google_sign_in_ios README). On macOS, open `macos/Runner.xcworkspace` in Xcode → Runner → Signing & Capabilities, pick your team and add **Keychain Sharing**: Firebase Auth keeps the session in the keychain. Network and file-access entitlements are already set. |
| Web | Works as is. Images loaded from Storage need CORS on the bucket (a `cors.json` is added with the data-sync phase). |
| Windows | Works through Firebase's C++ desktop SDK, which Firebase labels beta. Google sign-in on Windows comes in a later phase; until then the button is hidden. |
| Linux | Not supported yet (no Firebase SDK). |

## 5. Security rules

Firestore and Storage rules are added to the repo with the data-sync phase and
deployed with `firebase deploy --only firestore:rules,storage`.
