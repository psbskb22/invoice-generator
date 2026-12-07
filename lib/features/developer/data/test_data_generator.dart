import 'dart:math';

import '../../../core/data/address.dart';
import '../../../core/data/json.dart';
import '../../../core/data/local_store.dart';
import '../../../core/data/stores.dart';
import '../../../core/gst/gstin.dart';
import '../../business/domain/business.dart';
import '../../customers/domain/customer.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../items/domain/item.dart';
import '../../payments/data/payment_repository.dart';
import '../../payments/domain/invoice_balance.dart';
import '../../payments/domain/payment.dart';
import '../../recurring/data/recurring_repository.dart';
import '../../recurring/domain/recurring_profile.dart';
import '../../recurring/domain/schedule.dart';

/// How many test records there are of each kind.
class TestDataSummary {
  const TestDataSummary({
    this.customers = 0,
    this.items = 0,
    this.documents = 0,
    this.payments = 0,
    this.schedules = 0,
  });

  final int customers;
  final int items;

  /// Invoices, quotes and credit notes.
  final int documents;
  final int payments;
  final int schedules;

  int get total => customers + items + documents + payments + schedules;

  @override
  String toString() =>
      '$customers customers, $items items, $documents documents, '
      '$payments payments and $schedules recurring schedules';
}

/// Fills the business with made-up records that reach every screen and
/// state, for testing by hand. Offered in settings in debug builds only.
///
/// What it makes:
/// - invoices unpaid, partly paid, paid in instalments, settled by credit
///   notes, voided, in draft, and overdue in every age bracket;
/// - quotes in every status, one of them turned into an invoice;
/// - credit notes, issued and in draft;
/// - payments by every method;
/// - recurring schedules running, upcoming, paused and ended;
/// - sales within the state and to other states, to registered (B2B) and
///   unregistered (B2C) customers, at every GST rate, with reverse charge,
///   prices including tax, discounts and a line without an HSN/SAC code;
/// - 14 months of paid history, spanning two financial years, for charts.
///
/// Everything goes through the repositories, so records are numbered,
/// totalled and checked like the user's own, and they sync. The business
/// profile is left alone. Ids start with [idPrefix], which is how [remove]
/// tells test records from the user's own; they are the same on every run,
/// so generating again replaces the records instead of adding more.
class TestDataGenerator {
  TestDataGenerator(
    this._stores,
    this._business, {
    DateTime Function()? clock,
    this._seed = 2026,
  }) : _today = Json.dateOnly((clock ?? DateTime.now)());

  static const idPrefix = 'dev-';

  final Stores _stores;
  final Business _business;
  final DateTime _today;
  final int _seed;

  /// The simulated time while the records are made, so each is dated when
  /// it would have happened.
  late DateTime _now = _today;
  late Random _random = Random(_seed);
  var _sequence = 0;

  late final _documents = DocumentRepository(
    _stores.documents,
    clock: _clock,
    newId: _nextId,
  );
  late final _payments = PaymentRepository(
    _stores.payments,
    credits: _documents,
    clock: _clock,
    newId: _nextId,
  );
  late final _recurring = RecurringRepository(
    _stores.recurring,
    _documents,
    clock: _clock,
    newId: _nextId,
  );

  final _steps = <_Step>[];
  var _customers = <String, Customer>{};
  var _items = <String, Item>{};

  /// Documents and schedules by their key in the plan, latest version.
  final _documentsByKey = <String, Document>{};
  final _profilesByKey = <String, RecurringProfile>{};

  /// When the customers and items were added, before any document.
  DateTime get _start => _today.subtract(const Duration(days: 430));

  DateTime _clock() => _now;

  String _nextId() => '$idPrefix${(++_sequence).toString().padLeft(4, '0')}';

  /// Replaces any earlier test data with a fresh set. [onProgress] hears
  /// what is being done, to show while it runs.
  Future<TestDataSummary> generate({
    void Function(String step)? onProgress,
  }) async {
    onProgress?.call('Removing earlier test data');
    await remove();
    _reset();

    onProgress?.call('Adding customers and items');
    for (final customer in _customers.values) {
      await _stores.customers.save(customer);
    }
    for (final item in _items.values) {
      await _stores.items.save(item);
    }

    _planHistory();
    _planScenarios();
    _planQuotes();
    _planRecurring();
    final steps = [..._steps]
      ..sort(
        (a, b) => a.day != b.day
            ? a.day.compareTo(b.day)
            : a.order.compareTo(b.order),
      );
    for (final (index, step) in steps.indexed) {
      if (index % 20 == 0) {
        onProgress?.call(
          'Adding documents and payments ($index of ${steps.length})',
        );
      }
      _now = _today.add(
        Duration(days: step.day, hours: 9, minutes: index % 480),
      );
      await step.run();
    }
    return summary();
  }

  /// Deletes every test record here and, after the next sync, everywhere.
  /// The user's own records stay. Returns how many were deleted.
  Future<int> remove() async {
    var removed = 0;
    for (final store in _scoped) {
      for (final id in await store.ids()) {
        if (!id.startsWith(idPrefix)) continue;
        await store.delete(id);
        removed++;
      }
    }
    return removed;
  }

  /// The test records there are now.
  Future<TestDataSummary> summary() async {
    Future<int> count(LocalStore<Object> store) async =>
        (await store.ids()).where((id) => id.startsWith(idPrefix)).length;
    return TestDataSummary(
      customers: await count(_stores.customers),
      items: await count(_stores.items),
      documents: await count(_stores.documents),
      payments: await count(_stores.payments),
      schedules: await count(_stores.recurring),
    );
  }

  /// Payments before the documents they pay, documents before customers.
  List<LocalStore<Object>> get _scoped => [
    _stores.payments,
    _stores.recurring,
    _stores.documents,
    _stores.items,
    _stores.customers,
  ];

  void _reset() {
    _sequence = 0;
    _random = Random(_seed);
    _now = _start;
    _steps.clear();
    _documentsByKey.clear();
    _profilesByKey.clear();
    _customers = _makeCustomers();
    _items = _makeItems();
  }

  // ── Plan ─────────────────────────────────────────────────────────────────

  /// Two or three invoices a month for the 14 months before last, all paid,
  /// so charts and the sales report have a past to show.
  void _planHistory() {
    const buyers = [
      'sharma',
      'patel',
      'dsouza',
      'gupta',
      'ananya',
      'meera',
      'agro',
      'cafe',
    ];
    for (var month = 14; month >= 2; month--) {
      final count = 2 + _random.nextInt(2);
      for (var n = 0; n < count; n++) {
        final key = 'history-$month-$n';
        final day = -30 * month + _random.nextInt(28);
        final stock = [..._everydayStock]..shuffle(_random);
        _invoice(key, day, buyers[_random.nextInt(buyers.length)], [
          for (final item in stock.take(1 + _random.nextInt(3)))
            _l(
              item,
              qty: _quantity(_items[item]!),
              discountBp: _random.nextInt(5) == 0 ? 500 : 0,
            ),
        ], dueDays: _random.nextBool() ? 15 : 30);
        if (_random.nextInt(4) == 0) {
          _pay(key, day + 3, _anyMethod(), share: 0.5);
        }
        _pay(key, day + 5 + _random.nextInt(20), _anyMethod());
      }
    }
  }

  /// Invoices and credit notes in every state the screens and reports
  /// tell apart.
  void _planScenarios() {
    // Unpaid, one in each age bracket of the receivables report.
    _invoice('overdue-10', -40, 'gupta', [
      _l('paper', qty: 20),
      _l('keyboard', qty: 3),
    ], dueDays: 30);
    _invoice('overdue-45', -75, 'patel', [
      _l('fabric', qty: 150, discountBp: 500),
      _l('packing'),
    ], dueDays: 30);
    _pay('overdue-45', -50, PaymentMethod.bankTransfer, share: 0.4);
    _invoice('overdue-75', -105, 'dsouza', [
      _l('chair', qty: 4),
      _l('training'),
    ], dueDays: 30);
    // Over ₹1 lakh to an unregistered buyer in another state: B2CL in
    // GSTR-1, and its credit note goes in CDNUR.
    _invoice('b2cl', -150, 'vikram', [_l('gold', qty: 2)], dueDays: 30);
    _pay('b2cl', -140, PaymentMethod.upi, share: 0.25);
    _credit(
      'b2cl-return',
      'b2cl',
      -130,
      lines: [0],
      quantity: 1,
      reason: 'One coin returned unopened.',
    );

    // Not yet due: unpaid, and partly paid.
    _invoice('due-soon', -5, 'sharma', [
      _l('monitor', qty: 2),
      _l('keyboard', qty: 2),
    ], dueDays: 15);
    _invoice('part-paid', -3, 'agro', [
      _l('rice', qty: 500),
      _l('vegetables', qty: 200),
      _l('fabric', qty: 100),
    ], dueDays: 30);
    _pay('part-paid', -1, PaymentMethod.cheque, share: 0.5);

    // Paid in three instalments, by three methods.
    _invoice('instalments', -35, 'sharma', [
      _l('website'),
      _l('amc'),
    ], dueDays: 15);
    _pay('instalments', -30, PaymentMethod.upi, share: 0.3);
    _pay('instalments', -20, PaymentMethod.cheque, share: 0.3);
    _pay('instalments', -12, PaymentMethod.bankTransfer);

    // Settled by a credit note alone (CDNR in GSTR-1), and by a credit note
    // and a payment (netted off in B2CS).
    _invoice('credited', -60, 'gupta', [_l('drinks', qty: 10)]);
    _credit(
      'credited-return',
      'credited',
      -55,
      reason: 'Whole consignment returned: wrong flavour.',
    );
    _invoice('part-credited', -30, 'ananya', [
      _l('chair'),
      _l('paper', qty: 5),
    ]);
    _credit(
      'part-credited-return',
      'part-credited',
      -25,
      lines: [1],
      reason: 'Paper returned: damp packs.',
    );
    _pay('part-credited', -10, PaymentMethod.cash);

    // Cancelled after issue.
    _invoice('voided', -20, 'meera', [_l('consulting', qty: 4)]);
    _status('voided', -19, DocumentStatus.voided);

    // The customer pays the GST under reverse charge.
    _invoice('reverse-charge', -15, 'kumar', [
      _l('transport', qty: 2),
    ], reverseCharge: true);
    _pay('reverse-charge', -8, PaymentMethod.bankTransfer);

    // Prices typed including GST.
    _invoice('tax-inclusive', -12, 'cafe', [
      _l('chair', qty: 2, inclusive: true),
      _l('drinks', qty: 3, inclusive: true),
    ], pricesIncludeTax: true);

    // Every current GST rate on one invoice, with discounts.
    _invoice('every-rate', -8, 'patel', [
      _l('vegetables', qty: 50),
      _l('diamond'),
      _l('gold'),
      _l('fabric', qty: 40, discountBp: 1000),
      _l('monitor', discountBp: 500),
      _l('drinks', qty: 5),
    ], dueDays: 30);

    // No due date, so never overdue.
    _invoice('no-due-date', -25, 'cafe', [
      _l('packing', qty: 3),
      _l('paper', qty: 10),
    ], noDueDate: true);

    // Enough lines to run onto a second PDF page.
    _invoice('long', -6, 'agro', [
      for (var n = 0; n < 24; n++)
        _l(_everydayStock[n % _everydayStock.length], qty: 1 + n % 5),
    ], dueDays: 30);

    // A line without an HSN/SAC code, which GST reports warn about.
    _invoice('missing-code', -18, 'gupta', [_l('monitor'), _l('installation')]);
    _pay(
      'missing-code',
      -10,
      PaymentMethod.other,
      reference: 'Adjusted against advance',
    );

    // A walk-in sale with no customer details, paid on the spot.
    _invoice('walk-in', -2, 'walkIn', [
      _l('vegetables', qty: 3),
      _l('rice', qty: 5),
    ], dueDays: 0);
    _pay('walk-in', -2, PaymentMethod.cash);

    // Issued today, due after the business's default days.
    _invoice('today', 0, 'meera', [_l('consulting', qty: 2)]);

    // Drafts: an invoice ready to issue, one just started, and a credit
    // note.
    _invoice('draft', -1, 'dsouza', [
      _l('training'),
      _l('consulting', qty: 6),
    ], issue: false);
    _invoice('empty-draft', 0, null, const [], issue: false);
    _credit(
      'draft-return',
      'overdue-10',
      -3,
      lines: [0],
      quantity: 2,
      reason: 'Two packs short-delivered.',
      issue: false,
    );
  }

  /// A quote in every status, one of them invoiced and paid.
  void _planQuotes() {
    _quote('quote-draft', -2, 'vikram', [_l('gold')], issue: false);
    _quote('quote-sent', -10, 'agro', [_l('website'), _l('amc')]);
    _quote('quote-expired', -50, 'cafe', [_l('training')], validDays: 15);
    _quote('quote-accepted', -14, 'sharma', [
      _l('monitor', qty: 10),
      _l('keyboard', qty: 10),
    ]);
    _status('quote-accepted', -9, DocumentStatus.accepted);
    _quote('quote-declined', -40, 'meera', [_l('consulting', qty: 20)]);
    _status('quote-declined', -33, DocumentStatus.declined);
    _quote('quote-converted', -45, 'patel', [
      _l('fabric', qty: 300),
      _l('transport'),
    ]);
    _status('quote-converted', -42, DocumentStatus.accepted);
    _step(-40, () async {
      final quote = _documentsByKey['quote-converted']!;
      final invoice = await _documents.convertQuote(quote, _business);
      _documentsByKey['quote-converted'] = (await _documents.byId(quote.id))!;
      _documentsByKey['from-quote'] = await _documents.issue(
        invoice,
        _business,
      );
    });
    _pay('from-quote', -20, PaymentMethod.card);
  }

  /// Schedules running, upcoming, paused and ended, and the app opening
  /// once a week to make the invoices that fall due.
  void _planRecurring() {
    // Runs monthly and issues its invoices; all but the latest are paid.
    _schedule(
      'retainer',
      -95,
      'sharma',
      [_l('amc', description: 'IT support retainer, monthly', rupees: 4500)],
      RecurrenceFrequency.monthly,
      startDay: -95,
      dueDays: 10,
      issueAutomatically: true,
    );
    final retainerStart = _today.add(const Duration(days: -95));
    for (var n = 0; n < 3; n++) {
      final run = RecurrenceFrequency.monthly.occurrence(retainerStart, n);
      final day = run.difference(_today).inDays + 10;
      if (day >= 0) continue;
      _step(day, () async {
        final profile = _profilesByKey['retainer']!;
        final invoice = await _documents.byId('${profile.id}-${Json.day(run)}');
        if (invoice != null && InvoiceBalance.tracks(invoice)) {
          await _record(invoice, PaymentMethod.bankTransfer);
        }
      });
    }

    // First run still to come.
    _schedule(
      'quarterly',
      -1,
      'agro',
      [_l('training')],
      RecurrenceFrequency.quarterly,
      startDay: 20,
    );

    // Made one draft, then paused; resuming catches up on the missed weeks.
    _schedule(
      'weekly',
      -27,
      'ananya',
      [_l('vegetables', qty: 15), _l('rice', qty: 10)],
      RecurrenceFrequency.weekly,
      startDay: -27,
      dueDays: 7,
    );
    _step(-16, () async {
      _profilesByKey['weekly'] = await _recurring.setActive(
        _profilesByKey['weekly']!,
        false,
      );
    });

    // Past its end date, with its one draft never issued.
    _schedule(
      'ended',
      -400,
      'gupta',
      [_l('amc')],
      RecurrenceFrequency.yearly,
      startDay: -400,
      endDay: -200,
    );

    for (var day = -98; day <= 0; day += 7) {
      _step(day, () async {
        await _recurring.catchUp(_business, today: _now);
      });
    }
  }

  // ── Plan steps ───────────────────────────────────────────────────────────

  /// Runs [run] on [day] (days from today; negative is the past). Steps on
  /// the same day run in the order they were planned.
  void _step(int day, Future<void> Function() run) =>
      _steps.add(_Step(day, _steps.length, run));

  /// An invoice on [day], due [dueDays] later (the business default when
  /// `null`), issued unless [issue] is false.
  void _invoice(
    String key,
    int day,
    String? customer,
    List<DocumentLine> lines, {
    int? dueDays,
    bool noDueDate = false,
    bool reverseCharge = false,
    bool pricesIncludeTax = false,
    bool issue = true,
  }) => _document(
    key,
    day,
    DocumentType.invoice,
    customer,
    lines,
    dueDays: dueDays,
    noDueDate: noDueDate,
    reverseCharge: reverseCharge,
    pricesIncludeTax: pricesIncludeTax,
    issue: issue,
  );

  /// A quote on [day], valid for [validDays].
  void _quote(
    String key,
    int day,
    String customer,
    List<DocumentLine> lines, {
    int validDays = 30,
    bool issue = true,
  }) => _document(
    key,
    day,
    DocumentType.quote,
    customer,
    lines,
    dueDays: validDays,
    issue: issue,
  );

  void _document(
    String key,
    int day,
    DocumentType type,
    String? customer,
    List<DocumentLine> lines, {
    int? dueDays,
    bool noDueDate = false,
    bool reverseCharge = false,
    bool pricesIncludeTax = false,
    bool issue = true,
  }) => _step(day, () async {
    var document = _documents
        .newDraft(
          type,
          _business,
          customer: customer == null ? null : _customers[customer]!,
        )
        .copyWith(
          lines: lines,
          reverseCharge: reverseCharge,
          pricesIncludeTax: pricesIncludeTax,
        );
    if (noDueDate) {
      document = document.copyWith(clearDueDate: true);
    } else if (dueDays != null) {
      document = document.copyWith(
        dueDate: document.issueDate.add(Duration(days: dueDays)),
      );
    }
    _documentsByKey[key] = issue
        ? await _documents.issue(document, _business)
        : await _documents.save(document, _business);
  });

  /// A credit note on [day] against invoice [invoiceKey], for the lines at
  /// [lines] (all when `null`), each cut to [quantity] when given.
  void _credit(
    String key,
    String invoiceKey,
    int day, {
    List<int>? lines,
    double? quantity,
    required String reason,
    bool issue = true,
  }) => _step(day, () async {
    final draft = _documents.creditNoteFor(
      _documentsByKey[invoiceKey]!,
      _business,
    );
    final kept = [
      for (final (index, line) in draft.lines.indexed)
        if (lines == null || lines.contains(index))
          quantity == null ? line : _withQuantity(line, quantity),
    ];
    final note = draft.copyWith(lines: kept, notes: reason);
    _documentsByKey[key] = issue
        ? await _documents.issue(note, _business)
        : await _documents.save(note, _business);
  });

  void _status(String key, int day, DocumentStatus status) =>
      _step(day, () async {
        _documentsByKey[key] = await _documents.setStatus(
          _documentsByKey[key]!,
          status,
          _business,
        );
      });

  /// A payment on [day] against invoice [key]: [share] of its total, or
  /// all that is left when `null`.
  void _pay(
    String key,
    int day,
    PaymentMethod method, {
    double? share,
    String? reference,
  }) => _step(day, () async {
    await _record(
      _documentsByKey[key]!,
      method,
      share: share,
      reference: reference,
    );
  });

  Future<void> _record(
    Document invoice,
    PaymentMethod method, {
    double? share,
    String? reference,
  }) async {
    final draft = await _payments.newPayment(invoice);
    final amount = share == null
        ? draft.amountPaise
        // Whole rupees, as people pay.
        : min(
            draft.amountPaise,
            (invoice.totalPaise * share / 100).round() * 100,
          );
    await _payments.record(
      Payment(
        id: draft.id,
        documentId: invoice.id,
        date: draft.date,
        amountPaise: amount,
        method: method,
        reference: reference ?? _referenceFor(method),
        createdAt: _now,
      ),
      invoice,
      _business,
    );
  }

  /// A schedule made on [day] that repeats an invoice to [customer], with
  /// its first run [startDay] days from today and its last by [endDay].
  void _schedule(
    String key,
    int day,
    String customer,
    List<DocumentLine> lines,
    RecurrenceFrequency frequency, {
    required int startDay,
    int? endDay,
    int dueDays = 15,
    bool issueAutomatically = false,
  }) => _step(day, () async {
    final draft = _documents.newDraft(
      DocumentType.invoice,
      _business,
      customer: _customers[customer]!,
    );
    final template = draft.copyWith(
      lines: lines,
      dueDate: draft.issueDate.add(Duration(days: dueDays)),
    );
    _profilesByKey[key] = await _recurring.createFrom(
      template,
      frequency: frequency,
      startDate: _today.add(Duration(days: startDay)),
      endDate: endDay == null ? null : _today.add(Duration(days: endDay)),
      issueAutomatically: issueAutomatically,
    );
  });

  // ── Lines ────────────────────────────────────────────────────────────────

  /// Items an ordinary sale is made of: not the gold and diamonds.
  static const _everydayStock = [
    'monitor',
    'keyboard',
    'chair',
    'paper',
    'fabric',
    'rice',
    'vegetables',
    'drinks',
    'website',
    'amc',
    'consulting',
    'training',
    'packing',
  ];

  /// A line for catalog item [key], priced the way the line editor prices
  /// it: with tax added or taken out when the document's prices differ
  /// from the item's ([inclusive] is the document's).
  DocumentLine _l(
    String key, {
    num qty = 1,
    int discountBp = 0,
    bool inclusive = false,
    int? rupees,
    String? description,
  }) {
    final item = _items[key]!;
    var rate = rupees == null ? item.ratePaise : rupees * 100;
    if (item.priceIncludesTax != inclusive && item.gstRateBp > 0) {
      rate = item.priceIncludesTax
          ? (rate * 10000 / (10000 + item.gstRateBp)).round()
          : (rate * (10000 + item.gstRateBp) / 10000).round();
    }
    return DocumentLine(
      id: _nextId(),
      itemId: item.id,
      description: description ?? item.name,
      hsnSac: item.hsnSac,
      quantity: qty.toDouble(),
      unit: item.unit,
      ratePaise: rate,
      discountBp: discountBp,
      gstRateBp: item.gstRateBp,
    );
  }

  static DocumentLine _withQuantity(DocumentLine line, double quantity) =>
      DocumentLine(
        id: line.id,
        itemId: line.itemId,
        description: line.description,
        hsnSac: line.hsnSac,
        quantity: quantity,
        unit: line.unit,
        ratePaise: line.ratePaise,
        discountBp: line.discountBp,
        gstRateBp: line.gstRateBp,
      );

  /// A plausible quantity for one sale of [item].
  num _quantity(Item item) => switch (item.unit) {
    'KGS' => 10 * (1 + _random.nextInt(20)),
    'MTR' => 25 * (1 + _random.nextInt(8)),
    'PAC' || 'BOX' => 5 * (1 + _random.nextInt(6)),
    _ when item.ratePaise >= 1000000 => 1,
    _ => 1 + _random.nextInt(6),
  };

  PaymentMethod _anyMethod() =>
      PaymentMethod.values[_random.nextInt(PaymentMethod.values.length)];

  String? _referenceFor(PaymentMethod method) => switch (method) {
    PaymentMethod.upi => '${_digits(12)}@upi',
    PaymentMethod.bankTransfer => 'UTR ${_digits(16)}',
    PaymentMethod.cheque => 'Cheque ${_digits(6)}',
    PaymentMethod.card => 'Card ending ${_digits(4)}',
    PaymentMethod.cash || PaymentMethod.other => null,
  };

  String _digits(int count) =>
      [for (var i = 0; i < count; i++) _random.nextInt(10)].join();

  // ── Customers and items ──────────────────────────────────────────────────

  String get _home => _business.stateCode;

  /// States other than the business's, for inter-state sales.
  List<String> get _away => [
    for (final code in const ['27', '07', '33', '24', '36', '19'])
      if (code != _home) code,
  ];

  static const _cities = {
    '07': ('New Delhi', '110001'),
    '19': ('Kolkata', '700001'),
    '24': ('Ahmedabad', '380009'),
    '27': ('Mumbai', '400001'),
    '29': ('Bengaluru', '560001'),
    '33': ('Chennai', '600002'),
    '36': ('Hyderabad', '500003'),
  };

  /// An address in [stateCode]: in the business's own city when that is
  /// its state.
  Address _address(String stateCode, String? line1, {String? line2}) {
    final home = stateCode == _home;
    final city = _cities[stateCode];
    return Address(
      line1: line1,
      line2: line2,
      city: (home ? _business.address.city : null) ?? city?.$1,
      pincode: home ? _business.address.pincode : city?.$2,
      stateCode: stateCode,
    );
  }

  /// A valid GSTIN for [pan] in [stateCode].
  static String _gstin(String stateCode, String pan) {
    final first14 = '$stateCode${pan}1Z';
    return '$first14${Gstin.checkCharacter(first14)}';
  }

  Map<String, Customer> _makeCustomers() {
    final away = _away;
    var count = 0;
    Customer customer(
      String name, {
      String? state,
      String? pan,
      String? line1,
      String? line2,
      Address? shipping,
      String? email,
      String? phone,
      String? notes,
    }) => Customer(
      id: '${idPrefix}customer-${(++count).toString().padLeft(2, '0')}',
      name: name,
      gstin: pan == null ? null : _gstin(state!, pan),
      billingAddress: state == null
          ? const Address()
          : _address(state, line1, line2: line2),
      shippingAddress: shipping,
      email: email,
      phone: phone,
      notes: notes,
      createdAt: _start,
    );

    // Emails use example.com, which cannot receive mail.
    return {
      'sharma': customer(
        'Sharma Electronics Pvt Ltd',
        state: _home,
        pan: 'AAKCS4821M',
        line1: '14, Commercial Street',
        email: 'accounts@sharma-electronics.example.com',
        phone: '+91 90000 00101',
        notes: 'Prefers invoices by email. Pays by NEFT within 15 days.',
      ),
      'patel': customer(
        'Patel Textiles LLP',
        state: away[0],
        pan: 'AAJFP7315Q',
        line1: '201, Textile Market',
        line2: 'Ring Road',
        shipping: _address(away[0], 'Godown 7, Industrial Estate'),
        email: 'purchase@pateltextiles.example.com',
        phone: '+91 90000 00102',
      ),
      // The apostrophe checks quoting in SQL and on PDFs.
      'dsouza': customer(
        "D'Souza Interiors",
        state: away[1],
        pan: 'ABMFD2290L',
        line1: '3rd Floor, Lotus House',
        phone: '+91 90000 00103',
      ),
      'gupta': customer(
        'Gupta General Stores',
        state: _home,
        pan: 'AADFG6402R',
        line1: '56, Main Bazaar',
        email: 'gupta.stores@example.com',
        phone: '+91 90000 00104',
      ),
      'kumar': customer(
        'Kumar Cement Works',
        state: _home,
        pan: 'AAGFK1187D',
        line1: 'Plot 9, Industrial Area',
        email: 'billing@kumarcement.example.com',
        notes: 'Pays the GST on our transport invoices under reverse charge.',
      ),
      'ananya': customer(
        'Ananya Rao',
        state: _home,
        line1: '22, 4th Cross',
        phone: '+91 90000 00106',
      ),
      'vikram': customer(
        'Vikram Malhotra',
        state: away[2],
        line1: 'B-14, Green Park',
        email: 'vikram.malhotra@example.com',
        phone: '+91 90000 00107',
      ),
      'meera': customer(
        'Meera Nair',
        state: away[3],
        line1: 'Flat 5A, Sea View Apartments',
        email: 'meera.nair@example.com',
      ),
      // No address, GSTIN, email or phone.
      'walkIn': customer('Walk-in customer'),
      'agro': customer(
        'Sri Venkateshwara Agro Industries and Cold Storage Private Limited',
        state: _home,
        pan: 'AAECS5536H',
        line1: 'Survey No. 112/3, Near APMC Yard, Opposite Old Water Tank',
        line2: 'Industrial Area, Phase II',
        email: 'accounts@svagro.example.com',
        phone: '+91 90000 00110',
      ),
      'cafe': customer(
        'Café Mocha & Co.',
        state: _home,
        line1: 'Shop 3, Church Street',
        email: 'hello@cafemocha.example.com',
        phone: '+91 90000 00111',
      ),
      // Nothing billed yet.
      'lakshmi': customer(
        'Lakshmi Caterers',
        state: away[4],
        pan: 'AAMFL9043B',
        line1: '7, Temple Road',
        phone: '+91 90000 00112',
        notes: 'New customer: nothing billed yet.',
      ),
    };
  }

  Map<String, Item> _makeItems() {
    var count = 0;
    Item item(
      String name,
      String? code,
      String unit,
      int rupees,
      int gstRateBp, {
      ItemKind kind = ItemKind.goods,
      String? description,
      bool inclusive = false,
    }) => Item(
      id: '${idPrefix}item-${(++count).toString().padLeft(2, '0')}',
      name: name,
      description: description,
      kind: kind,
      hsnSac: code,
      unit: unit,
      ratePaise: rupees * 100,
      gstRateBp: gstRateBp,
      priceIncludesTax: inclusive,
      createdAt: _start,
    );
    const service = ItemKind.service;

    return {
      'monitor': item(
        'LED monitor 24 inch',
        '8528',
        'NOS',
        12499,
        1800,
        description: 'Full HD IPS panel, HDMI and DisplayPort',
      ),
      'keyboard': item(
        'Wireless keyboard and mouse',
        '8471',
        'SET',
        1899,
        1800,
      ),
      'chair': item(
        'Ergonomic office chair',
        '9401',
        'NOS',
        8850,
        1800,
        inclusive: true,
        description: 'Price includes GST',
      ),
      'paper': item('A4 copier paper, 500 sheets', '4802', 'PAC', 340, 1800),
      'fabric': item('Cotton shirting fabric', '5208', 'MTR', 185, 500),
      'rice': item('Basmati rice', '1006', 'KGS', 96, 500),
      'vegetables': item(
        'Fresh vegetables',
        '0709',
        'KGS',
        40,
        0,
        description: 'Nil-rated',
      ),
      'gold': item('Gold coin 10 g, 24 carat', '7118', 'NOS', 76500, 300),
      'diamond': item('Rough diamond, 1 carat', '7102', 'NOS', 45000, 25),
      'drinks': item(
        'Aerated soft drinks, crate of 24',
        '2202',
        'BOX',
        720,
        4000,
      ),
      'website': item(
        'Website design and development',
        '998314',
        'OTH',
        45000,
        1800,
        kind: service,
      ),
      'amc': item(
        'Annual maintenance contract',
        '998713',
        'OTH',
        24000,
        1800,
        kind: service,
      ),
      'consulting': item(
        'Business consulting, per hour',
        '998311',
        'OTH',
        2500,
        1800,
        kind: service,
      ),
      'transport': item(
        'Goods transport by road (GTA)',
        '996511',
        'OTH',
        18000,
        500,
        kind: service,
      ),
      'training': item(
        'Corporate training workshop',
        '999293',
        'OTH',
        35000,
        1800,
        kind: service,
      ),
      'installation': item(
        'Installation charges',
        null,
        'OTH',
        1500,
        1800,
        kind: service,
        description: 'No SAC code, so GST reports flag it',
      ),
      'packing': item(
        'Packing and forwarding',
        '998540',
        'OTH',
        650,
        1800,
        kind: service,
        description:
            'Corrugated boxes, bubble wrap and loading at our warehouse, '
            'billed per consignment',
      ),
    };
  }
}

/// One thing that happens in the made-up past.
class _Step {
  _Step(this.day, this.order, this.run);

  /// Days from today; negative is the past.
  final int day;

  /// Planning order, which settles steps on the same day.
  final int order;
  final Future<void> Function() run;
}
