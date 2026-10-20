import '../domain/document.dart';

/// Where each document type lives in the app.
extension DocumentTypeRoutes on DocumentType {
  String get path => switch (this) {
    DocumentType.invoice => '/invoices',
    DocumentType.quote => '/quotes',
    DocumentType.creditNote => '/credit-notes',
  };

  String get pluralLabel => switch (this) {
    DocumentType.invoice => 'Invoices',
    DocumentType.quote => 'Quotes',
    DocumentType.creditNote => 'Credit notes',
  };

  /// What the second date means for this type.
  String get dueLabel => switch (this) {
    DocumentType.invoice => 'Due date',
    DocumentType.quote => 'Valid until',
    DocumentType.creditNote => 'Due date',
  };
}
