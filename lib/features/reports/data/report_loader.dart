import 'package:flutter/foundation.dart';

import '../../business/domain/business.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../payments/data/payment_repository.dart';
import '../domain/report_data.dart';

/// Reads everything the dashboard and reports need from the local
/// database.
class ReportLoader {
  ReportLoader(this._documents, this._payments);

  final DocumentRepository _documents;
  final PaymentRepository _payments;

  /// Changes that should reload a report.
  List<Listenable> get triggers => [_documents.revision, _payments.revision];

  Future<ReportData> load(Business business) async => ReportData(
    business: business,
    documents: [
      ...await _documents.list(type: DocumentType.invoice),
      ...await _documents.list(type: DocumentType.creditNote),
    ],
    payments: await _payments.list(),
  );
}
