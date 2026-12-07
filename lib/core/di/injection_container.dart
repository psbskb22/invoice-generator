import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:just_di/just_di.dart';
import 'package:just_storage/just_storage.dart';

import '../auth/google_auth.dart';
import '../network/network_info.dart';
import '../services/file_export_service.dart';
import '../session/session_controller.dart';
import '../sync/firestore_remote_store.dart';
import '../sync/remote_store.dart';

// Auth
import '../../features/auth/data/datasources/auth_local_data_source.dart';
import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/get_current_user.dart';
import '../../features/auth/domain/usecases/reset_password.dart';
import '../../features/auth/domain/usecases/sign_in_with_email_and_password.dart';
import '../../features/auth/domain/usecases/sign_in_with_google.dart';
import '../../features/auth/domain/usecases/sign_out.dart';
import '../../features/auth/domain/usecases/sign_up_with_email_and_password.dart';
import '../../features/auth/presentation/controller/auth_controller.dart';

/// Registers app-wide dependencies. Call after `Firebase.initializeApp`.
///
/// [desktopGoogleClientId] and [desktopGoogleClientSecret] are the OAuth
/// "Desktop app" client for Google sign-in on Windows; empty hides it there.
///
/// Per-user services (database, stores, sync) live in the session's own
/// scope; see [SessionController].
Future<void> init({
  required JustSecureStorage secureStorage,
  String desktopGoogleClientId = '',
  String desktopGoogleClientSecret = '',
}) async {
  // External
  JustDi.registerSingleton<JustSecureStorage>(secureStorage);
  JustDi.registerLazySingleton(() => InternetConnection());
  JustDi.registerLazySingleton(() => FirebaseAuth.instance);
  JustDi.registerLazySingleton(() => FirebaseFirestore.instance);
  JustDi.registerLazySingleton(
    () => GoogleAuth(
      auth: JustDi.get(),
      desktopClientId: desktopGoogleClientId,
      desktopClientSecret: desktopGoogleClientSecret,
      appName: 'Invoice Generator',
    ),
  );

  // Core
  JustDi.registerLazySingleton<NetworkInfo>(
    () => NetworkInfoImpl(JustDi.get()),
  );
  JustDi.registerLazySingleton<RemoteStore>(
    () => FirestoreRemoteStore(JustDi.get()),
  );
  JustDi.registerLazySingleton(() => FileExportService());

  // Auth
  JustDi.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(
      auth: JustDi.get(),
      firestore: JustDi.get(),
      google: JustDi.get(),
    ),
  );
  JustDi.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSourceImpl(storage: JustDi.get()),
  );
  JustDi.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      remoteDataSource: JustDi.get(),
      localDataSource: JustDi.get(),
      networkInfo: JustDi.get(),
    ),
  );
  JustDi.registerLazySingleton(() => SignInWithEmailAndPassword(JustDi.get()));
  JustDi.registerLazySingleton(() => SignUpWithEmailAndPassword(JustDi.get()));
  JustDi.registerLazySingleton(() => SignInWithGoogle(JustDi.get()));
  JustDi.registerLazySingleton(() => SignOut(JustDi.get()));
  JustDi.registerLazySingleton(() => GetCurrentUser(JustDi.get()));
  JustDi.registerLazySingleton(() => ResetPassword(JustDi.get()));

  // App-wide controllers
  JustDi.registerLazySingleton(
    () => AuthController(
      signInWithEmailAndPassword: JustDi.get(),
      signUpWithEmailAndPassword: JustDi.get(),
      signInWithGoogle: JustDi.get(),
      signOut: JustDi.get(),
      getCurrentUser: JustDi.get(),
      resetPassword: JustDi.get(),
      googleSignInAvailable: JustDi.get<GoogleAuth>().isSupported,
    ),
    dispose: (controller) => controller.dispose(),
  );
  JustDi.registerLazySingleton(
    () => SessionController(
      auth: JustDi.get(),
      remote: JustDi.get(),
      network: JustDi.get(),
    ),
    dispose: (session) => session.dispose(),
  );
}
