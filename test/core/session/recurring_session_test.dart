import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/core/session/session_controller.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_controller.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_state.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/recurring/data/recurring_repository.dart';
import 'package:invoice_generator/features/recurring/domain/recurring_profile.dart';

import '../../features/auth/presentation/controller/auth_controller_test.dart'
    show MockAuthRepository, buildController;
import '../sync/fake_remote_store.dart';
import 'session_controller_test.dart' show FakeNetwork;

void main() {
  final user = UserEntity(
    id: 'u1',
    email: 'priya@acme.in',
    createdAt: DateTime(2026),
  );
  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders',
    stateCode: '29',
    createdAt: DateTime(2026),
  );

  late AuthController auth;
  late SessionController session;

  setUp(() {
    auth = buildController(MockAuthRepository());
    session = SessionController(
      auth: auth,
      remote: FakeRemoteStore(),
      network: FakeNetwork(),
      // Every sign-in opens an empty database, like a new device.
      openDatabase: (_) => AppDatabase.inMemory(),
    );
  });

  tearDown(() => session.dispose());

  Future<void> waitFor(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test(
    'opening the app makes the recurring invoices missed while away',
    () async {
      auth.state.value = Authenticated(user);
      await waitFor(() => session.state.value is SessionNeedsBusiness);
      await session.createBusiness(business);

      final now = DateTime.now();
      final today = DateTime.utc(now.year, now.month, now.day);
      final profile = await session.get<RecurringRepository>().createFrom(
        Document(
          id: 'inv1',
          type: DocumentType.invoice,
          status: DocumentStatus.issued,
          party: const Party(
            name: 'Globex',
            address: Address(stateCode: '29'),
          ),
          issueDate: today,
          lines: const [
            DocumentLine(id: 'l1', description: 'Retainer', ratePaise: 500000),
          ],
          createdAt: now,
        ),
        frequency: RecurrenceFrequency.weekly,
        // Runs 14, 7 and 0 days ago: three are due.
        startDate: today.subtract(const Duration(days: 14)),
      );
      await session.syncNow();

      // Sign out and back in on a fresh device: the schedule comes down with
      // the first sync, and the missed invoices are made after it.
      auth.state.value = const Unauthenticated();
      await waitFor(() => session.state.value is SessionClosed);
      auth.state.value = Authenticated(user);
      await waitFor(() => session.state.value is SessionReady);

      var invoices = <Document>[];
      for (var i = 0; i < 200 && invoices.length < 3; i++) {
        invoices = await session.get<DocumentRepository>().list(
          type: DocumentType.invoice,
        );
        if (invoices.length < 3) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      expect(invoices, hasLength(3));
      expect(invoices.every((d) => d.recurringId == profile.id), isTrue);
      expect(invoices.every((d) => d.isDraft), isTrue);
      expect(invoices.map((d) => d.issueDate).toSet(), {
        today.subtract(const Duration(days: 14)),
        today.subtract(const Duration(days: 7)),
        today,
      });
      final updated = await session.get<RecurringRepository>().byId(profile.id);
      expect(updated!.generatedCount, 3);
      expect(updated.nextRun, today.add(const Duration(days: 7)));
    },
  );
}
