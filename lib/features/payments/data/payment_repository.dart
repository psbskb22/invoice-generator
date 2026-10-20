import 'package:just_signals/just_signals.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/json.dart';
import '../../../core/data/local_store.dart';
import '../../../core/database/sql.dart';
import '../../../core/format/money.dart';
import '../../../core/gst/financial_year.dart';
import '../../business/domain/business.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../documents/domain/document_numbering.dart';
import '../domain/invoice_balance.dart';
import '../domain/payment.dart';

/// A payment that cannot be recorded, with a message to show.
class PaymentRejected implements Exception {
  const PaymentRejected(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Payments against invoices, each numbered as a receipt.
class PaymentRepository {
  PaymentRepository(
    this._payments, {
    this._credits,
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final LocalStore<Payment> _payments;

  /// Credit notes reduce what is due; without them nothing is credited.
  final CreditLookup? _credits;
  final DateTime Function() _clock;
  final String Function() _newId;

  /// Bumps whenever any payment changes, here or through sync.
  Signal<int> get revision => _payments.revision;

  Future<Payment?> byId(String id) => _payments.byId(id);

  /// Newest first; optionally only those for one invoice or customer.
  Future<List<Payment>> list({String? documentId, String? customerId}) async {
    final conditions = [
      if (documentId != null) 'document_id = ${Sql.value(documentId)}',
      if (customerId != null) 'customer_id = ${Sql.value(customerId)}',
    ];
    final payments = await _payments.find(
      where: conditions.isEmpty ? null : conditions.join(' AND '),
    );
    // Same day: the later receipt first.
    return payments..sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });
  }

  /// Total paid against each invoice that has payments.
  Future<Map<String, int>> paidByDocument() async {
    final paid = <String, int>{};
    for (final payment in await _payments.find()) {
      paid.update(
        payment.documentId,
        (sum) => sum + payment.amountPaise,
        ifAbsent: () => payment.amountPaise,
      );
    }
    return paid;
  }

  Future<int> paidFor(String documentId) async {
    var paid = 0;
    for (final payment in await list(documentId: documentId)) {
      paid += payment.amountPaise;
    }
    return paid;
  }

  Future<InvoiceBalance> balanceOf(Document invoice) async => InvoiceBalance.of(
    invoice,
    paidPaise: await paidFor(invoice.id),
    creditedPaise: await _credits?.creditedFor(invoice.id) ?? 0,
  );

  /// The balance of each of [invoices], by id.
  Future<Map<String, InvoiceBalance>> balances(
    Iterable<Document> invoices,
  ) async {
    final paid = await paidByDocument();
    final credited = await _credits?.creditedByInvoice() ?? const {};
    return {
      for (final invoice in invoices)
        invoice.id: InvoiceBalance.of(
          invoice,
          paidPaise: paid[invoice.id] ?? 0,
          creditedPaise: credited[invoice.id] ?? 0,
        ),
    };
  }

  /// A payment for [invoice] dated today, for the whole balance.
  Future<Payment> newPayment(Document invoice) async => Payment(
    id: _newId(),
    documentId: invoice.id,
    customerId: invoice.customerId,
    date: Json.dateOnly(_clock()),
    amountPaise: (await balanceOf(invoice)).balancePaise,
    createdAt: _clock(),
  );

  /// Records [payment] against [invoice] with the next receipt number of
  /// its financial year. Throws [PaymentRejected] when the invoice cannot
  /// take it.
  Future<Payment> record(
    Payment payment,
    Document invoice,
    Business business,
  ) async {
    if (!InvoiceBalance.tracks(invoice)) {
      throw const PaymentRejected(
        'Payments can be recorded only on issued invoices.',
      );
    }
    if (payment.amountPaise <= 0) {
      throw const PaymentRejected('Enter an amount above zero.');
    }
    final balance = (await balanceOf(invoice)).balancePaise;
    if (payment.amountPaise > balance) {
      throw PaymentRejected(
        'That is more than the ${Money.format(balance)} still due.',
      );
    }

    final numbers = [
      for (final existing in await _payments.find()) ?existing.receiptNumber,
    ];
    final recorded = Payment(
      id: payment.id,
      documentId: invoice.id,
      customerId: invoice.customerId,
      date: payment.date,
      amountPaise: payment.amountPaise,
      method: payment.method,
      reference: _blankToNull(payment.reference),
      notes: _blankToNull(payment.notes),
      receiptNumber: DocumentNumbering.next(
        numbers,
        prefix: business.numbering.receiptPrefix,
        financialYear: FinancialYear.of(payment.date),
        digits: business.numbering.digits,
      ),
      createdAt: payment.createdAt,
    );
    await _payments.save(recorded);
    return recorded;
  }

  /// Removes a payment recorded by mistake; the invoice owes it again.
  Future<void> delete(Payment payment) => _payments.delete(payment.id);

  static String? _blankToNull(String? text) =>
      text == null || text.trim().isEmpty ? null : text.trim();
}
