import 'package:material_ui/material_ui.dart';

import '../../../../core/layout/window_size.dart';

/// Frame for the sign-in, sign-up and reset screens: a brand panel beside the
/// form on wide screens, the form alone on phones.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = WindowSize.of(context).showsListAndDetail;

    final form = SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) ...[
                  Icon(
                    Icons.receipt_long,
                    size: 56,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: wide ? TextAlign.start : TextAlign.center,
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: wide ? TextAlign.start : TextAlign.center,
                  ),
                ],
                const SizedBox(height: 32),
                child,
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: wide
          ? Row(
              children: [
                const Expanded(child: _BrandPanel()),
                Expanded(child: form),
              ],
            )
          : form,
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  static const _highlights = [
    (Icons.verified_outlined, 'GST-ready invoices with HSN/SAC and UPI QR'),
    (Icons.cloud_sync_outlined, 'Works offline and syncs when you are back'),
    (Icons.devices_outlined, 'Phone, tablet, web and desktop'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onPrimary = theme.colorScheme.onPrimary;

    return ColoredBox(
      color: theme.colorScheme.primary,
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.receipt_long, size: 56, color: onPrimary),
            const SizedBox(height: 24),
            Text(
              'Invoice Generator',
              style: theme.textTheme.displaySmall?.copyWith(
                color: onPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Invoices, quotes and payments for your business.',
              style: theme.textTheme.titleMedium?.copyWith(
                color: onPrimary.withValues(alpha: 0.85),
              ),
            ),
            const SizedBox(height: 40),
            for (final (icon, text) in _highlights)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  children: [
                    Icon(icon, color: onPrimary),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
