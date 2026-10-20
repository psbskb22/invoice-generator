import 'package:flutter/material.dart';
import 'package:just_di/just_di.dart';
import 'package:just_firebase/just_firebase.dart'
    show FirebaseManager, JustFirebaseConfig;
import 'package:just_signals/just_signals.dart';
import 'package:just_storage/just_storage.dart';

import 'core/di/injection_container.dart' as di;
import 'features/auth/presentation/controller/auth_controller.dart';
import 'features/auth/presentation/controller/auth_state.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'pages/home_page.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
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

  @override
  void initState() {
    super.initState();
    _auth.checkAuthStatus();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Invoice Generator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFDDA109),
          primary: const Color(0xFFDDA109),
          secondary: const Color(0xFFE1B64A),
        ),
        useMaterial3: true,
      ),
      home: SignalBuilder<AuthState>(
        signal: _auth.state,
        builder: (context, state, _) {
          if (state is AuthLoading || state is AuthInitial) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          } else if (state is Authenticated) {
            return const HomePage();
          } else {
            return const LoginPage();
          }
        },
      ),
    );
  }
}
