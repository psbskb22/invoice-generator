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
| Web | Works as is. Images loaded from Storage need CORS on the bucket: `gsutil cors set cors.json gs://invoice-generator-334e5.firebasestorage.app`. |
| Windows | Works through Firebase's C++ desktop SDK, which Firebase labels beta. For Google sign-in, see [Google sign-in on Windows](#google-sign-in-on-windows); without it the Google button is hidden. |
| Linux | Not supported yet (no Firebase SDK). |

## 5. Security rules

`firestore.rules` and `storage.rules` let each user read and write only their
own business (`businesses/{id}` and everything under it). Because
`firebase.json` is generated and gitignored, add the rules to your local copy
once:

```json
"firestore": { "rules": "firestore.rules" },
"storage": { "rules": "storage.rules" }
```

Then deploy:

```bash
firebase deploy --only firestore:rules,storage
```

Until the rules are deployed, Firestore uses whatever rules the project has
now; the app's sync fails if they deny access.

## 6. Data layout

```
businesses/{businessId}        the business profile (ownerUid, GSTIN, …)
  customers/{id}
  items/{id}
  documents/{id}               invoices, quotes and credit notes
  payments/{id}
  recurring/{id}
users/{uid}                    profile written at sign-up
```

Every record carries `updatedAt` (device time, decides conflicts),
`deletedAt` (deletions are kept as tombstones) and `syncedAt` (server time,
used to pull changes). The app keeps a full copy of the business in a local
just_database per signed-in user and syncs in the background.

## Google sign-in on Windows

google_sign_in has no Windows support, so the app signs in through the
system browser instead (OAuth for native apps with a loopback redirect and
PKCE, in `lib/core/auth/desktop_google_sign_in_io.dart`). It needs its own
OAuth client:

1. [Google Cloud Console](https://console.cloud.google.com/apis/credentials)
   for the Firebase project → **Create credentials → OAuth client ID** →
   application type **Desktop app**. Google treats a desktop client's secret
   as public, so it is fine to build it into the app.
2. Copy `google_desktop.env.example` to `google_desktop.env` (gitignored by
   `*.env`) and fill in `GOOGLE_DESKTOP_CLIENT_ID` and
   `GOOGLE_DESKTOP_CLIENT_SECRET`.
3. Run or build with the file:
   ```bash
   just flutter run -d windows --dart-define-from-file=google_desktop.env
   just flutter build windows --dart-define-from-file=google_desktop.env
   ```

Clicking **Continue with Google** opens the browser; after choosing an
account, the tab says you can return to Invoice Generator and the app is
signed in. Google must be enabled under Authentication → Sign-in method.
