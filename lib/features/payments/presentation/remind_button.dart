import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../documents/domain/document.dart';
import '../domain/invoice_balance.dart';
import '../domain/payment_reminder.dart';

/// Sends a payment reminder through the user's own WhatsApp or email, or
/// copies the message to paste anywhere.
class RemindButton extends StatelessWidget {
  const RemindButton({
    super.key,
    required this.invoice,
    required this.balance,
    this.compact = false,
  });

  final Document invoice;
  final InvoiceBalance balance;

  /// An icon alone, for list rows.
  final bool compact;

  PaymentReminder get _reminder => PaymentReminder(
    invoice: invoice,
    business: currentBusiness(),
    balance: balance,
    today: DateTime.now(),
  );

  Future<void> _open(BuildContext context, Uri uri, String app) async {
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      opened = false;
    }
    if (!opened && context.mounted) {
      showMessage(context, 'Could not open $app', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final party = invoice.party;
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.chat_outlined),
          onPressed: () =>
              _open(context, _reminder.whatsApp(party?.phone), 'WhatsApp'),
          child: Text(
            party?.phone?.isNotEmpty == true
                ? 'WhatsApp ${party!.phone}'
                : 'WhatsApp',
          ),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.email_outlined),
          onPressed: () =>
              _open(context, _reminder.email(party?.email), 'your email app'),
          child: Text(
            party?.email?.isNotEmpty == true
                ? 'Email ${party!.email}'
                : 'Email',
          ),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.copy_outlined),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: _reminder.message));
            if (context.mounted) showMessage(context, 'Reminder copied');
          },
          child: const Text('Copy message'),
        ),
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        return compact
            ? IconButton(
                tooltip: 'Remind',
                icon: const Icon(Icons.notifications_active_outlined),
                onPressed: toggle,
              )
            : OutlinedButton.icon(
                onPressed: toggle,
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Remind'),
              );
      },
    );
  }
}
