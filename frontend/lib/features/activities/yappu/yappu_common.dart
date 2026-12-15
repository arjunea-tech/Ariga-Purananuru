import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/bs.dart';

/// A 30-second countdown shared by the timed yappu games: `setInterval(…, 1000)`
/// that calls [onEnd] when it reaches zero.
mixin Countdown<T extends StatefulWidget> on State<T> {
  Timer? _timer;
  int timeLeft = 30;

  void startCountdown(int seconds, VoidCallback onEnd) {
    stopCountdown();
    timeLeft = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (timeLeft <= 1) {
          timeLeft = 0;
          stopCountdown();
          onEnd();
        } else {
          timeLeft--;
        }
      });
    });
  }

  void stopCountdown() {
    _timer?.cancel();
    _timer = null;
  }

  /// Runs [fn] after [ms] if the widget is still mounted.
  void later(int ms, VoidCallback fn) => Future.delayed(Duration(milliseconds: ms), () {
    if (mounted) fn();
  });

  @override
  void dispose() {
    stopCountdown();
    super.dispose();
  }
}

/// Rounded progress bar (`.progress` / `.timer-bar`).
class Bar extends StatelessWidget {
  const Bar({super.key, required this.value, this.height = 10, this.color, this.gradient, this.background = Bs.slate200});

  final double value;
  final double height;
  final Color? color;
  final Gradient? gradient;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.centerLeft,
      child: AnimatedFractionallySizedBox(
        duration: const Duration(milliseconds: 900),
        widthFactor: value.clamp(0.0, 1.0),
        heightFactor: 1,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, gradient: gradient, borderRadius: BorderRadius.circular(999)),
        ),
      ),
    );
  }
}

/// Small rounded label (`.badge`).
class Badge2 extends StatelessWidget {
  const Badge2(this.text, {super.key, this.color = Bs.primarySubtle, this.textColor = Bs.primary, this.fontSize = 14, this.icon});

  final String text;
  final Color color;
  final Color textColor;
  final double fontSize;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 2, color: textColor), const SizedBox(width: 6)],
          Flexible(child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: textColor, fontWeight: FontWeight.w700, fontSize: fontSize))),
        ],
      ),
    );
  }
}

/// Two-column grid that sizes rows to their content.
class Grid2 extends StatelessWidget {
  const Grid2({super.key, required this.children, this.gap = 12, this.columns = 2});

  final List<Widget> children;
  final double gap;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) cells.add(SizedBox(width: gap));
        cells.add(Expanded(child: i + j < children.length ? children[i + j] : const SizedBox()));
      }
      if (rows.isNotEmpty) rows.add(SizedBox(height: gap));
      rows.add(IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: cells)));
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

/// The asai formula options for 1, 2 or 3 syllables.
List<String> asaiFormulas(int syllables) {
  if (syllables == 1) return const ['நேர்', 'நிரை'];
  if (syllables == 2) return const ['நேர் + நேர்', 'நேர் + நிரை', 'நிரை + நேர்', 'நிரை + நிரை'];
  return const [
    'நேர் + நேர் + நேர்', 'நேர் + நேர் + நிரை', 'நேர் + நிரை + நேர்', 'நேர் + நிரை + நிரை',
    'நிரை + நேர் + நேர்', 'நிரை + நேர் + நிரை', 'நிரை + நிரை + நேர்', 'நிரை + நிரை + நிரை',
  ];
}

/// Gradient tile with a 6px "3D" ledge that sinks when pressed.
class Press3d extends StatefulWidget {
  const Press3d({super.key, required this.child, required this.onTap, required this.colors, required this.edge, required this.border, this.radius = 16, this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 14)});

  final Widget child;
  final VoidCallback? onTap;
  final List<Color> colors;
  final Color edge;
  final Color border;
  final double radius;
  final EdgeInsets padding;

  @override
  State<Press3d> createState() => Press3dState();
}

class Press3dState extends State<Press3d> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final drop = _down ? 6.0 : 0.0;
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 100),
        padding: EdgeInsets.only(top: drop, bottom: 6 - drop),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          padding: widget.padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: widget.colors, begin: Alignment.topCenter, end: Alignment.bottomCenter),
            border: Border.all(color: widget.border, width: 2),
            borderRadius: BorderRadius.circular(widget.radius),
            boxShadow: [BoxShadow(color: widget.edge, offset: Offset(0, 6 - drop)), const BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, 8))],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
