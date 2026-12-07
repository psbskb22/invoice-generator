import 'package:material_ui/material_ui.dart';

/// The app icon, for the sidebar and the sign-in screens.
///
/// Drawn by tool/app_icon/generate_app_icon.py with the platform icons.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/logo.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}
