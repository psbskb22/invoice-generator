import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:just_di/just_di.dart';
import 'package:just_firebase/just_firebase.dart';
import 'package:just_storage/just_storage.dart';

import '../network/network_info.dart';
import '../services/file_export_service.dart';
import '../services/pdf_export_service.dart';
import '../services/excel_export_service.dart';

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

// Company Config
import '../../features/company_config/data/datasources/company_local_data_source.dart';
import '../../features/company_config/data/datasources/company_remote_data_source.dart';
import '../../features/company_config/data/repositories/company_repository_impl.dart';
import '../../features/company_config/domain/repositories/company_repository.dart';
import '../../features/company_config/domain/usecases/create_company.dart';
import '../../features/company_config/domain/usecases/get_company.dart';
import '../../features/company_config/domain/usecases/update_company.dart';
import '../../features/company_config/domain/usecases/upload_logo.dart';
import '../../features/company_config/presentation/controller/company_controller.dart';

// Invoice
import '../../features/invoice/data/datasources/invoice_remote_data_source.dart';
import '../../features/invoice/data/repositories/invoice_repository_impl.dart';
import '../../features/invoice/domain/repositories/invoice_repository.dart';
import '../../features/invoice/domain/usecases/create_invoice.dart';
import '../../features/invoice/domain/usecases/get_invoices.dart';

/// Registers every dependency. Call after [FirebaseManager.initialize], with
/// the same [secureStorage] instance passed to it.
Future<void> init({required JustSecureStorage secureStorage}) async {
  // External
  JustDi.registerSingleton<JustSecureStorage>(secureStorage);
  JustDi.registerLazySingleton(() => InternetConnection());
  JustDi.registerLazySingleton(() => FirebaseManager().auth);
  JustDi.registerLazySingleton(() => FirebaseManager().firestore);
  JustDi.registerLazySingleton(() => FirebaseManager().storage);

  // Core
  JustDi.registerLazySingleton<NetworkInfo>(
    () => NetworkInfoImpl(JustDi.get()),
  );
  JustDi.registerLazySingleton(() => FileExportService());
  JustDi.registerLazySingleton(() => PdfExportService());
  JustDi.registerLazySingleton(() => ExcelExportService());

  // Auth Feature
  // Data sources
  JustDi.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(
      auth: JustDi.get(),
      firestore: JustDi.get(),
    ),
  );
  JustDi.registerLazySingleton<AuthLocalDataSource>(
    () => AuthLocalDataSourceImpl(storage: JustDi.get()),
  );

  // Repository
  JustDi.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      remoteDataSource: JustDi.get(),
      localDataSource: JustDi.get(),
      networkInfo: JustDi.get(),
    ),
  );

  // Use cases
  JustDi.registerLazySingleton(() => SignInWithEmailAndPassword(JustDi.get()));
  JustDi.registerLazySingleton(() => SignUpWithEmailAndPassword(JustDi.get()));
  JustDi.registerLazySingleton(() => SignInWithGoogle(JustDi.get()));
  JustDi.registerLazySingleton(() => SignOut(JustDi.get()));
  JustDi.registerLazySingleton(() => GetCurrentUser(JustDi.get()));
  JustDi.registerLazySingleton(() => ResetPassword(JustDi.get()));

  // Controller — one session for the whole app
  JustDi.registerLazySingleton(
    () => AuthController(
      signInWithEmailAndPassword: JustDi.get(),
      signUpWithEmailAndPassword: JustDi.get(),
      signInWithGoogle: JustDi.get(),
      signOut: JustDi.get(),
      getCurrentUser: JustDi.get(),
      resetPassword: JustDi.get(),
      googleSignInAvailable: FirebaseManager().auth.supportsGoogleSignIn,
    ),
    dispose: (controller) => controller.dispose(),
  );

  // Company Config Feature
  // Data sources
  JustDi.registerLazySingleton<CompanyRemoteDataSource>(
    () => CompanyRemoteDataSourceImpl(
      firestore: JustDi.get(),
      storage: JustDi.get(),
    ),
  );
  JustDi.registerLazySingleton<CompanyLocalDataSource>(
    () => CompanyLocalDataSourceImpl(storage: JustDi.get()),
  );

  // Repository
  JustDi.registerLazySingleton<CompanyRepository>(
    () => CompanyRepositoryImpl(
      remoteDataSource: JustDi.get(),
      localDataSource: JustDi.get(),
      networkInfo: JustDi.get(),
    ),
  );

  // Use cases
  JustDi.registerLazySingleton(() => CreateCompany(JustDi.get()));
  JustDi.registerLazySingleton(() => UpdateCompany(JustDi.get()));
  JustDi.registerLazySingleton(() => GetCompany(JustDi.get()));
  JustDi.registerLazySingleton(() => UploadLogo(JustDi.get()));

  // Controller — a new one per screen; the owner disposes it
  JustDi.registerFactory(
    () => CompanyController(
      createCompany: JustDi.get(),
      updateCompany: JustDi.get(),
      getCompany: JustDi.get(),
      uploadLogo: JustDi.get(),
    ),
  );

  // Invoice Feature
  // Data sources
  JustDi.registerLazySingleton<InvoiceRemoteDataSource>(
    () => InvoiceRemoteDataSourceImpl(firestore: JustDi.get()),
  );

  // Repository
  JustDi.registerLazySingleton<InvoiceRepository>(
    () => InvoiceRepositoryImpl(
      remoteDataSource: JustDi.get(),
      networkInfo: JustDi.get(),
    ),
  );

  // Use cases
  JustDi.registerLazySingleton(() => CreateInvoice(JustDi.get()));
  JustDi.registerLazySingleton(() => GetInvoices(JustDi.get()));
}
