import 'package:equatable/equatable.dart';

import '../../../core/data/json.dart';
import '../../documents/domain/document.dart';

enum RecurrenceFrequency {
  weekly('Weekly'),
  monthly('Monthly'),
  quarterly('Quarterly'),
  yearly('Yearly');

  const RecurrenceFrequency(this.label);
  final String label;
}

/// Creates a copy of [template] as a new invoice on a schedule. Due
/// invoices are created when the app opens, catching up on missed runs.
class RecurringProfile extends Equatable {
  const RecurringProfile({
    required this.id,
    required this.template,
    required this.frequency,
    required this.startDate,
    required this.createdAt,
    this.endDate,
    this.nextRun,
    this.generatedCount = 0,
    this.active = true,
    this.issueAutomatically = false,
  });

  final String id;

  /// The invoice to copy: party, lines, notes and terms.
  final Document template;
  final RecurrenceFrequency frequency;
  final DateTime startDate;

  /// Last date an invoice may be created; `null` repeats indefinitely.
  final DateTime? endDate;

  /// Next date an invoice is due; `null` once the schedule has ended.
  final DateTime? nextRun;
  final int generatedCount;
  final bool active;

  /// Issue (number) the created invoices right away instead of leaving
  /// drafts to review.
  final bool issueAutomatically;
  final DateTime createdAt;

  String? get customerId => template.customerId;

  RecurringProfile copyWith({
    Document? template,
    RecurrenceFrequency? frequency,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? nextRun,
    int? generatedCount,
    bool? active,
    bool? issueAutomatically,
    bool clearEndDate = false,
    bool clearNextRun = false,
  }) => RecurringProfile(
    id: id,
    template: template ?? this.template,
    frequency: frequency ?? this.frequency,
    startDate: startDate ?? this.startDate,
    endDate: clearEndDate ? null : endDate ?? this.endDate,
    nextRun: clearNextRun ? null : nextRun ?? this.nextRun,
    generatedCount: generatedCount ?? this.generatedCount,
    active: active ?? this.active,
    issueAutomatically: issueAutomatically ?? this.issueAutomatically,
    createdAt: createdAt,
  );

  factory RecurringProfile.fromJson(Map<String, dynamic> json) =>
      RecurringProfile(
        id: json['id'] as String,
        template: Document.fromJson(json['template'] as Map<String, dynamic>),
        frequency: RecurrenceFrequency.values.byName(
          json['frequency'] as String,
        ),
        startDate: Json.parseDay(json['startDate'] as String),
        endDate: Json.parseDayOrNull(json['endDate']),
        nextRun: Json.parseDayOrNull(json['nextRun']),
        generatedCount: json['generatedCount'] as int? ?? 0,
        active: json['active'] as bool? ?? true,
        issueAutomatically: json['issueAutomatically'] as bool? ?? false,
        createdAt: Json.parseMoment(json['createdAt']),
      );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'template': template.toJson(),
    'frequency': frequency.name,
    'startDate': Json.day(startDate),
    'endDate': endDate == null ? null : Json.day(endDate!),
    'nextRun': nextRun == null ? null : Json.day(nextRun!),
    'generatedCount': generatedCount,
    'active': active,
    'issueAutomatically': issueAutomatically,
    'createdAt': Json.moment(createdAt),
  });

  @override
  List<Object?> get props => [
    id,
    template,
    frequency,
    startDate,
    endDate,
    nextRun,
    generatedCount,
    active,
    issueAutomatically,
    createdAt,
  ];
}
