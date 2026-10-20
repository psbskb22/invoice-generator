import 'package:just_signals/just_signals.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/json.dart';
import '../../../core/data/local_store.dart';
import '../../business/domain/business.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../domain/recurring_profile.dart';
import '../domain/schedule.dart';

/// Invoices that repeat on a schedule, and making the ones that are due.
class RecurringRepository {
  RecurringRepository(
    this._profiles,
    this._documents, {
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final LocalStore<RecurringProfile> _profiles;
  final DocumentRepository _documents;
  final DateTime Function() _clock;
  final String Function() _newId;

  Signal<int> get revision => _profiles.revision;

  Future<RecurringProfile?> byId(String id) => _profiles.byId(id);

  /// Active schedules first, soonest next run first.
  Future<List<RecurringProfile>> list() async {
    final profiles = await _profiles.find();
    return profiles..sort((a, b) {
      if (a.active != b.active) return a.active ? -1 : 1;
      final an = a.nextRun, bn = b.nextRun;
      if (an == null || bn == null) return an == null ? 1 : -1;
      return an.compareTo(bn);
    });
  }

  /// Invoices made by [profile], newest first.
  Future<List<Document>> invoicesOf(RecurringProfile profile) async => [
    for (final invoice in await _documents.list(type: DocumentType.invoice))
      if (invoice.recurringId == profile.id) invoice,
  ];

  /// A schedule that repeats [invoice]'s customer, lines, notes and terms.
  Future<RecurringProfile> createFrom(
    Document invoice, {
    required RecurrenceFrequency frequency,
    required DateTime startDate,
    DateTime? endDate,
    bool issueAutomatically = false,
  }) async {
    final profile = RecurringProfile(
      id: _newId(),
      template: _template(invoice),
      frequency: frequency,
      startDate: Json.dateOnly(startDate),
      endDate: endDate == null ? null : Json.dateOnly(endDate),
      issueAutomatically: issueAutomatically,
      createdAt: _clock(),
    );
    return save(profile);
  }

  /// Saves [profile] with its next run brought up to date.
  Future<RecurringProfile> save(RecurringProfile profile) async {
    final saved = profile.copyWith(
      nextRun: profile.runDate(profile.generatedCount),
      clearNextRun: profile.runDate(profile.generatedCount) == null,
    );
    await _profiles.save(saved);
    return saved;
  }

  Future<RecurringProfile> setActive(RecurringProfile profile, bool active) =>
      save(profile.copyWith(active: active));

  /// Stops the schedule. Invoices it made stay.
  Future<void> delete(RecurringProfile profile) => _profiles.delete(profile.id);

  /// Makes every invoice that is due by [today], including runs missed
  /// while the app was closed or offline, and returns them oldest first.
  ///
  /// Each run's invoice has a fixed id (schedule and date), so two devices
  /// catching up offline make the same invoice, which sync then merges,
  /// rather than two.
  Future<List<Document>> catchUp(Business business, {DateTime? today}) async {
    final day = today ?? _clock();
    final made = <Document>[];
    for (final profile in await _profiles.find()) {
      final runs = profile.dueRuns(day);
      if (runs.isEmpty) continue;
      for (final run in runs) {
        final invoice = invoiceFor(profile, run, business);
        if (await _documents.byId(invoice.id) != null) continue;
        made.add(
          profile.issueAutomatically && invoice.party != null
              ? await _documents.issue(invoice, business)
              : await _documents.save(invoice, business),
        );
      }
      await save(
        profile.copyWith(generatedCount: profile.generatedCount + runs.length),
      );
    }
    return made..sort((a, b) => a.issueDate.compareTo(b.issueDate));
  }

  /// The draft invoice [profile] makes on [run].
  Document invoiceFor(
    RecurringProfile profile,
    DateTime run,
    Business business,
  ) {
    final template = profile.template;
    final id = '${profile.id}-${Json.day(run)}';
    final dueDays = template.dueDate == null
        ? business.defaultDueDays
        : template.dueDate!.difference(template.issueDate).inDays;
    return Document(
      id: id,
      type: DocumentType.invoice,
      issueDate: run,
      dueDate: run.add(Duration(days: dueDays)),
      customerId: template.customerId,
      party: template.party,
      placeOfSupply: template.placeOfSupply,
      reverseCharge: template.reverseCharge,
      pricesIncludeTax: template.pricesIncludeTax,
      lines: [
        for (var i = 0; i < template.lines.length; i++)
          DocumentLine(
            id: '$id-$i',
            itemId: template.lines[i].itemId,
            description: template.lines[i].description,
            hsnSac: template.lines[i].hsnSac,
            quantity: template.lines[i].quantity,
            unit: template.lines[i].unit,
            ratePaise: template.lines[i].ratePaise,
            discountBp: template.lines[i].discountBp,
            gstRateBp: template.lines[i].gstRateBp,
          ),
      ],
      notes: template.notes,
      terms: template.terms,
      templateId: template.templateId,
      recurringId: profile.id,
      createdAt: _clock(),
    );
  }

  /// [invoice] without its number, status or links: what each run copies.
  static Document _template(Document invoice) => Document(
    id: 'template',
    type: DocumentType.invoice,
    issueDate: invoice.issueDate,
    dueDate: invoice.dueDate,
    customerId: invoice.customerId,
    party: invoice.party,
    placeOfSupply: invoice.placeOfSupply,
    reverseCharge: invoice.reverseCharge,
    pricesIncludeTax: invoice.pricesIncludeTax,
    lines: invoice.lines,
    notes: invoice.notes,
    terms: invoice.terms,
    templateId: invoice.templateId,
    totalPaise: invoice.totalPaise,
    createdAt: invoice.createdAt,
  );
}
