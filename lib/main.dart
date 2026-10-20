import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:just_di/just_di.dart';
import 'package:just_firebase/just_firebase.dart'
    show FirebaseManager, JustFirebaseConfig;
import 'package:just_storage/just_storage.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/di/injection_container.dart' as di;
import 'core/session/session_controller.dart';
import 'core/sync/sync_triggers.dart';
import 'features/auth/presentation/controller/auth_controller.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Real paths on the web (/invoices/42), not hash URLs (/#/invoices/42).
  usePathUrlStrategy();
  // One encrypted store for the whole app: separate instances over the same
  // file overwrite each other's keys.
  final secureStorage = await JustStorage.encrypted();
  await FirebaseManager().initialize(
    options: DefaultFirebaseOptions.currentPlatform,
    // The app uses neither; native Analytics collection is also switched off
    // in AndroidManifest.xml and Info.plist.
    config: const JustFirebaseConfig(
      enableAnalytics: false,
      enableRemoteConfig: false,
      // Google sign-in on Windows: an OAuth "Desktop app" client, passed
      // with --dart-define-from-file=google_desktop.env (see
      // google_desktop.env.example). Without it the Google button is hidden
      // there.
      desktopGoogleClientId: String.fromEnvironment('GOOGLE_DESKTOP_CLIENT_ID'),
      desktopGoogleClientSecret: String.fromEnvironment(
        'GOOGLE_DESKTOP_CLIENT_SECRET',
      ),
      appName: 'Invoice Generator',
    ),
    secureStorage: secureStorage,
  );
  await di.init(secureStorage: secureStorage);
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _auth = JustDi.get<AuthController>();
  final _session = JustDi.get<SessionController>();
  late final GoRouter _router = createRouter(_auth, _session);

  @override
  void initState() {
    super.initState();
    _auth.checkAuthStatus();
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Invoice Generator',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      routerConfig: _router,
      builder: (context, child) =>
          SyncTriggers(session: _session, network: JustDi.get(), child: child!),
    );
  }
}
