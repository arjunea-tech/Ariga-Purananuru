import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// Colour sets of the glassy top headers in `styles.css`
/// (`.learn-header`, `.page-header.orange-theme`, ...).
class HeaderTheme {
  const HeaderTheme(this.background, this.border, this.title);

  final Color background;
  final Color border;
  final Color title;

  static const learn = HeaderTheme(Color(0xBFDCFCE7), Color(0x2616A34A), Color(0xFF16A34A));
  static const orange = HeaderTheme(Color(0xBFFFEDD5), Color(0x26EA580C), Color(0xFFEA580C));
  static const blue = HeaderTheme(Color(0xBFDBEAFE), Color(0x262563EB), Color(0xFF2563EB));
  static const pink = HeaderTheme(Color(0xBFFCE7F3), Color(0x26DB2777), Color(0xFFDB2777));
  static const teal = HeaderTheme(Color(0xBFCCFBF1), Color(0x260D9488), Color(0xFF0D9488));
}

/// The rounded, blurred header bar at the top of each tab page.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.theme,
    required this.title,
    this.icon,
    this.onBack,
    this.backColor,
    this.backBackground = Colors.white,
    this.trailing,
  });

  final HeaderTheme theme;
  final String title;
  final IconData? icon;
  final VoidCallback? onBack;
  final Color? backColor;
  final Color backBackground;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: EdgeInsets.fromLTRB(18, top + 18, 18, 14),
          decoration: BoxDecoration(
            color: theme.background,
            border: Border(bottom: BorderSide(color: theme.border)),
            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
          ),
          child: SizedBox(
            height: 42,
            child: Row(
              children: [
                if (onBack != null) ...[
                  HeaderBackButton(onPressed: onBack!, color: backColor ?? theme.title, background: backBackground),
                  const SizedBox(width: 8),
                ],
                if (icon != null) ...[
                  Icon(icon, color: theme.title, size: 20),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 18.4, fontWeight: FontWeight.w800, color: theme.title, height: 1.2),
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 38px round back button with a chevron.
class HeaderBackButton extends StatelessWidget {
  const HeaderBackButton({super.key, required this.onPressed, required this.color, this.background = Colors.white});

  final VoidCallback onPressed;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: const CircleBorder(),
      elevation: 1,
      shadowColor: const Color(0x33000000),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(dimension: 38, child: Icon(Icons.chevron_left_rounded, color: color, size: 26)),
      ),
    );
  }
}

/// Small round icon chip shown at the right of a header.
class HeaderBadge extends StatelessWidget {
  const HeaderBadge({super.key, required this.icon, required this.color, this.background, this.size = 38});

  final IconData icon;
  final Color color;
  final Color? background;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: background ?? color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 2),
      ),
      child: Icon(icon, color: color, size: size * 0.45),
    );
  }
}
