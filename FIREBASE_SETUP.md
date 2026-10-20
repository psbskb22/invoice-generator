# Firebase Setup Guide

## Prerequisites
Before running the app, you need to set up Firebase:

### 1. Create a Firebase Project
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project" or use an existing project
3. Follow the setup wizard

### 2. Add Android App
1. In Firebase Console, click "Add app" and select Android
2. Enter your package name: `com.psbskb.invoicegenerator`
3. Download `google-services.json`
4. Place it in `android/app/` directory

### 3. Add iOS App (Optional)
1. In Firebase Console, click "Add app" and select iOS
2. Enter your bundle ID: `com.psbskb.invoicegenerator`
3. Download `GoogleService-Info.plist`
4. Place it in `ios/Runner/` directory

### 4. Enable Authentication Methods
1. In Firebase Console, go to Authentication > Sign-in method
2. Enable:
   - Email/Password
   - Google Sign-In

### 5. Set up Firestore Database
1. In Firebase Console, go to Firestore Database
2. Click "Create database"
3. Start in production mode or test mode
4. Choose your location

### 6. Set up Storage
1. In Firebase Console, go to Storage
2. Click "Get started"
3. Start in production mode or test mode

### 7. Configure Web (Optional)
1. In Firebase Console, click "Add app" and select Web
2. Register your app
3. Copy the Firebase configuration
4. Create `lib/firebase_options.dart` using FlutterFire CLI:
   ```
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```

## Running the App
After completing the setup:
```
flutter pub get
flutter run
```

## Important Notes
- The `google-services.json` and `GoogleService-Info.plist` files are .gitignored for security
- Make sure to set up Firebase Rules for security
- For production, update Security Rules in Firestore and Storage
