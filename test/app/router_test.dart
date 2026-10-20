import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/app/router.dart';
import 'package:invoice_generator/core/session/session_controller.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_state.dart';
import 'package:invoice_generator/features/business/domain/business.dart';

void main() {
  final user = UserEntity(id: 'u1', email: 'a@b.c', createdAt: DateTime(2026));
  final signedIn = Authenticated(user);
  final ready = SessionReady(
    user,
    Business(
      id: 'b1',
      ownerUid: 'u1',
      legalName: 'Acme',
      stateCode: '29',
      createdAt: DateTime(2026),
    ),
  );

  String? redirect(
    String location,
    AuthState auth, {
    SessionState session = const SessionClosed(),
    bool resolved = true,
  }) {
    return appRedirect(
      auth: auth,
      session: session,
      resolved: resolved,
      uri: Uri.parse(location),
    );
  }

  group('before the first sign-in check finishes', () {
    test('waits on the splash screen and remembers the destination', () {
      expect(
        redirect('/invoices/42', const AuthInitial(), resolved: false),
        '/splash?from=%2Finvoices%2F42',
      );
    });

    test('stays on the splash screen', () {
      expect(redirect('/splash', const AuthLoading(), resolved: false), isNull);
    });
  });

  group('signed out', () {
    test('sends private pages to sign-in, keeping where they were going', () {
      expect(
        redirect('/customers', const Unauthenticated()),
        '/sign-in?from=%2Fcustomers',
      );
    });

    test('carries the splash destination over to sign-in', () {
      expect(
        redirect('/splash?from=%2Finvoices%2F42', const Unauthenticated()),
        '/sign-in?from=%2Finvoices%2F42',
      );
    });

    test(
      'leaves the sign-in form alone while signing in or after an error',
      () {
        expect(redirect('/sign-in', const AuthLoading()), isNull);
        expect(redirect('/sign-in', const AuthError('nope')), isNull);
        expect(redirect('/sign-up', const Unauthenticated()), isNull);
        expect(redirect('/reset-password', const Unauthenticated()), isNull);
      },
    );
  });

  group('signed in, session not ready', () {
    test('waits on the splash screen while the session opens', () {
      expect(
        redirect(
          '/sign-in?from=%2Finvoices%2F42',
          signedIn,
          session: const SessionOpening(),
        ),
        '/splash?from=%2Finvoices%2F42',
      );
    });

    test('goes to setup when there is no business yet', () {
      expect(
        redirect('/splash', signedIn, session: SessionNeedsBusiness(user)),
        '/setup',
      );
      expect(
        redirect('/setup', signedIn, session: SessionNeedsBusiness(user)),
        isNull,
      );
    });

    test('goes to the offline screen when a new device cannot connect', () {
      expect(
        redirect('/dashboard', signedIn, session: SessionNeedsNetwork(user)),
        '/offline?from=%2Fdashboard',
      );
      expect(
        redirect('/dashboard', signedIn, session: const SessionFailed('x')),
        '/offline?from=%2Fdashboard',
      );
    });
  });

  group('signed in and ready', () {
    test('leaves the auth and gate pages for the remembered destination', () {
      expect(
        redirect('/sign-in?from=%2Finvoices%2F42', signedIn, session: ready),
        '/invoices/42',
      );
      expect(
        redirect('/setup?from=%2Fcustomers', signedIn, session: ready),
        '/customers',
      );
    });

    test('goes to the dashboard by default', () {
      expect(redirect('/sign-in', signedIn, session: ready), '/dashboard');
      expect(redirect('/splash', signedIn, session: ready), '/dashboard');
      expect(redirect('/offline', signedIn, session: ready), '/dashboard');
    });

    test('ignores destinations outside the app', () {
      expect(
        redirect(
          '/sign-in?from=https%3A%2F%2Fevil.example',
          signedIn,
          session: ready,
        ),
        '/dashboard',
      );
      expect(
        redirect('/sign-in?from=%2F%2Fevil.example', signedIn, session: ready),
        '/dashboard',
      );
    });

    test('keeps private pages', () {
      expect(redirect('/invoices/42', signedIn, session: ready), isNull);
    });
  });
}
