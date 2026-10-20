import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/app/router.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_state.dart';

void main() {
  final signedIn = Authenticated(
    UserEntity(id: 'u1', email: 'a@b.c', createdAt: DateTime(2026)),
  );

  String? redirect(String location, AuthState auth, {bool resolved = true}) {
    return authRedirect(
      auth: auth,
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

    test('leaves the sign-in form alone while signing in or after an error', () {
      expect(redirect('/sign-in', const AuthLoading()), isNull);
      expect(redirect('/sign-in', const AuthError('nope')), isNull);
      expect(redirect('/sign-up', const Unauthenticated()), isNull);
      expect(redirect('/reset-password', const Unauthenticated()), isNull);
    });
  });

  group('signed in', () {
    test('leaves the auth pages for the remembered destination', () {
      expect(redirect('/sign-in?from=%2Finvoices%2F42', signedIn), '/invoices/42');
    });

    test('goes to the dashboard by default', () {
      expect(redirect('/sign-in', signedIn), '/dashboard');
      expect(redirect('/splash', signedIn), '/dashboard');
    });

    test('ignores destinations outside the app', () {
      expect(redirect('/sign-in?from=https%3A%2F%2Fevil.example', signedIn), '/dashboard');
      expect(redirect('/sign-in?from=%2F%2Fevil.example', signedIn), '/dashboard');
    });

    test('keeps private pages', () {
      expect(redirect('/invoices/42', signedIn), isNull);
    });
  });
}
