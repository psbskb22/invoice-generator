import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../../../app/widgets/app_logo.dart';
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
                  const Center(child: AppLogo(size: 64)),
                  const SizedBox(height: 20),
                ],
                Text(
                  title,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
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

  // The app icon's gradient, the same in light and dark mode.
  static const _gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6366F1), AppTheme.seed, Color(0xFF3730A3)],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const onPrimary = Colors.white;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.all(Radius.circular(18)),
            boxShadow: [
              BoxShadow(
                color: Color(0x401E1B4B),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: AppLogo(size: 72),
        ),
        const SizedBox(height: 28),
        Text(
          'Invoice Generator',
          style: theme.textTheme.displaySmall?.copyWith(
            color: onPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Invoices, quotes and payments for your business.',
          style: theme.textTheme.titleMedium?.copyWith(
            color: onPrimary.withValues(alpha: 0.85),
            fontWeight: FontWeight.w400,
          ),
        ),
        const SizedBox(height: 40),
        for (final (icon, text) in _highlights)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: onPrimary.withValues(alpha: 0.14),
                    borderRadius: const BorderRadius.all(Radius.circular(10)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(icon, color: onPrimary, size: 20),
                  ),
                ),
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
    );

    return DecoratedBox(
      decoration: const BoxDecoration(gradient: _gradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soft rings so a wide panel is not one flat sheet of colour.
          const Positioned(top: -160, right: -120, child: _Ring(diameter: 420)),
          const Positioned(
            bottom: -220,
            left: -140,
            child: _Ring(diameter: 560),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(48),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.diameter});

  final double diameter;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.05),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
    );
  }
}
