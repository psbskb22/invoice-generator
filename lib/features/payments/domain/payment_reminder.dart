import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../business/domain/business.dart';
import '../../documents/domain/document.dart';
import 'invoice_balance.dart';

/// A reminder about an unpaid invoice, sent from the user's own WhatsApp or
/// email app, so no server is needed.
class PaymentReminder {
  const PaymentReminder({
    required this.invoice,
    required this.business,
    required this.balance,
    required this.today,
  });

  final Document invoice;
  final Business business;
  final InvoiceBalance balance;
  final DateTime today;

  String get _number => invoice.number ?? 'draft invoice';

  String get subject =>
      'Payment reminder: invoice $_number from ${business.displayName}';

  /// The message, one line per element.
  List<String> get lines {
    final name = invoice.party?.name;
    final due = invoice.dueDate;
    final days = balance.daysOverdue(today);
    final dated = 'invoice $_number dated ${Dates.medium(invoice.issueDate)}';
    final status = due == null
        ? 'This is a friendly reminder about $dated.'
        : days > 0
        ? 'This is a reminder that $dated was due on ${Dates.medium(due)} '
              'and is now $days ${days == 1 ? 'day' : 'days'} overdue.'
        : 'This is a friendly reminder that $dated is due on '
              '${Dates.medium(due)}.';
    final upiId = business.upiId?.trim() ?? '';
    final bank = business.bank;
    final account = [
      if (bank.accountName?.isNotEmpty == true) bank.accountName!,
      'A/c ${bank.accountNumber}',
      if (bank.ifsc?.isNotEmpty == true) 'IFSC ${bank.ifsc}',
    ].join(', ');

    return [
      name == null ? 'Hello,' : 'Hello $name,',
      '',
      status,
      balance.paidPaise > 0
          ? 'Balance due: ${Money.format(balance.balancePaise)} '
                '(of ${Money.format(balance.totalPaise)}).'
          : 'Amount due: ${Money.format(balance.balancePaise)}.',
      if (upiId.isNotEmpty) 'Pay by UPI: $upiId',
      if (!bank.isEmpty) 'Bank transfer: $account',
      '',
      'Please ignore this if you have already paid.',
      'Thank you,',
      business.displayName,
      if (business.phone?.isNotEmpty == true) business.phone!,
    ];
  }

  String get message => lines.join('\n');

  /// Opens WhatsApp with the message, to [phone] when known; otherwise
  /// WhatsApp asks whom to send it to.
  Uri whatsApp(String? phone) {
    final number = whatsAppNumber(phone);
    return Uri.parse(
      'https://wa.me/${number ?? ''}?text=${Uri.encodeComponent(message)}',
    );
  }

  /// Opens the email app with the message to [email], if known.
  Uri email(String? email) {
    final to = email?.trim() ?? '';
    // Mail apps expect CRLF line breaks in a mailto body.
    final body = Uri.encodeComponent(lines.join('\r\n'));
    return Uri.parse(
      'mailto:$to?subject=${Uri.encodeComponent(subject)}&body=$body',
    );
  }

  /// [phone] as WhatsApp wants it: digits with the country code, Indian
  /// numbers assumed when there is none. `null` when it is not a number.
  static String? whatsAppNumber(String? phone) {
    var digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length == 10) digits = '91$digits';
    return digits.length >= 11 && digits.length <= 15 ? digits : null;
  }
}
