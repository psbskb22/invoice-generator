import 'package:just_di/just_di.dart';

import '../core/session/session_controller.dart';
import '../features/business/domain/business.dart';

/// A service from the open session's scope (repositories, stores, sync).
T sessionGet<T extends Object>() => JustDi.get<SessionController>().get<T>();

/// The signed-in user's business. Screens inside the shell only exist while
/// the session is ready, so it is always set there.
Business currentBusiness() => JustDi.get<SessionController>().business!;
