class AppConstants {
  // App Info
  static const String appName = 'Invoice Generator';
  static const String appVersion = '1.0.0';

  // Shared Preferences Keys
  static const String keyIsLoggedIn = 'is_logged_in';
  static const String keyUserId = 'user_id';
  static const String keyUserEmail = 'user_email';
  static const String keyCompanyId = 'company_id';

  // Firestore Collections
  static const String usersCollection = 'users';
  static const String companiesCollection = 'companies';
  static const String invoicesCollection = 'invoices';

  // Storage Paths
  static const String companyLogosPath = 'company_logos';
  static const String invoiceAttachmentsPath = 'invoice_attachments';

  // Date Formats
  static const String dateFormat = 'dd/MM/yyyy';
  static const String dateTimeFormat = 'dd/MM/yyyy HH:mm';

  // Validation
  static const int minPasswordLength = 6;
  static const int maxCompanyNameLength = 100;
  static const int gstNumberLength = 15;

  // Invoice Status
  static const String statusDraft = 'draft';
  static const String statusPending = 'pending';
  static const String statusPaid = 'paid';
  static const String statusOverdue = 'overdue';
  static const String statusCancelled = 'cancelled';

  // Export Formats
  static const String exportFormatPdf = 'pdf';
  static const String exportFormatExcel = 'excel';

  // Error Messages
  static const String networkErrorMessage = 'No internet connection';
  static const String serverErrorMessage = 'Server error occurred';
  static const String cacheErrorMessage = 'Failed to load cached data';
  static const String authErrorMessage = 'Authentication failed';
  static const String unknownErrorMessage = 'An unknown error occurred';
}
