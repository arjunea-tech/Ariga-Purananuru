import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/session_storage.dart';
import '../../core/config/env.dart';
import '../../core/theme/app_theme.dart';

class _Tab {
  const _Tab(this.id, this.label, this.icon, this.color);
  final String id;
  final String label;
  final IconData icon;
  final Color color;
}

/// Same order, labels and colours as `student-tabs.ts` in the Ionic app.
/// Branch order must match the `StatefulShellRoute` branches in `app_router.dart`.
const _tabs = [
  _Tab('home', 'Home', Icons.home_rounded, AppColors.home),
  _Tab('learn', 'Learn', Icons.auto_stories_rounded, AppColors.learn),
  _Tab('games', 'Practice', Icons.sports_esports_rounded, AppColors.practice),
  _Tab('progress', 'Progress', Icons.bar_chart_rounded, AppColors.progress),
  _Tab('store', 'Store', Icons.storefront_rounded, AppColors.store),
  _Tab('profile', 'Profile', Icons.account_circle_rounded, AppColors.profile),
];

/// Marks an area (such as a horizontal carousel) where a horizontal swipe
/// must not switch tabs.
class NoTabSwipe extends StatelessWidget {
  const NoTabSwipe({super.key, required this.child});

  final Widget child;

  static bool _active = false;

  @override
  Widget build(BuildContext context) => Listener(onPointerDown: (_) => _active = true, child: child);
}

/// The persistent bottom navigation of `student-tabs`, with its horizontal
/// swipe between tabs and slide animation.
class TabsShell extends ConsumerStatefulWidget {
  const TabsShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<TabsShell> createState() => _TabsShellState();
}

class _TabsShellState extends ConsumerState<TabsShell> with SingleTickerProviderStateMixin {
  Offset? _down;
  int _direction = 0;

  // Slide-in when the tab changes (`slide-left` / `slide-right`, 450 ms).
  late final _slide = AnimationController(vsync: this, duration: const Duration(milliseconds: 400), value: 1);

  @override
  void didUpdateWidget(TabsShell old) {
    super.didUpdateWidget(old);
    if (old.shell.currentIndex != widget.shell.currentIndex && _direction != 0) _slide.forward(from: 0);
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  /// The store tab only exists for the public tenant (`filteredTabs`).
  List<int> _visible() {
    final tenant = ref.read(sessionStorageProvider).tenantCode;
    return [
      for (var i = 0; i < _tabs.length; i++)
        if (_tabs[i].id != 'store' || (Env.enableStore && tenant == 'PUBLIC')) i,
    ];
  }

  void _select(int branch, List<int> visible) {
    final current = widget.shell.currentIndex;
    if (branch != current) {
      _direction = visible.indexOf(branch) > visible.indexOf(current) ? 1 : -1;
    }
    // Tapping the active tab returns it to its first page, like replaceUrl navigation.
    widget.shell.goBranch(branch, initialLocation: branch == current);
  }

  void _onPointerUp(PointerUpEvent e, List<int> visible) {
    final start = _down;
    _down = null;
    if (start == null || NoTabSwipe._active) {
      NoTabSwipe._active = false;
      return;
    }
    final dx = e.position.dx - start.dx;
    final dy = e.position.dy - start.dy;
    if (dx.abs() > dy.abs() && dx.abs() > 60) {
      final pos = visible.indexOf(widget.shell.currentIndex);
      if (dx < 0 && pos < visible.length - 1) _select(visible[pos + 1], visible);
      if (dx > 0 && pos > 0) _select(visible[pos - 1], visible);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible();
    final index = widget.shell.currentIndex;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      body: Listener(
        onPointerDown: (e) {
          NoTabSwipe._active = false;
          _down = e.position;
        },
        onPointerUp: (e) => _onPointerUp(e, visible),
        child: AnimatedBuilder(
          animation: _slide,
          builder: (_, child) {
            final t = 1 - Curves.easeOutCubic.transform(_slide.value);
            return Opacity(
              opacity: 1 - t * 0.6,
              child: Transform.translate(offset: Offset(_direction * t * 60, 0), child: child),
            );
          },
          child: widget.shell,
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + bottom),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0x0D000000))),
          boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 20, offset: Offset(0, -4))],
        ),
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              for (final i in visible)
                Expanded(child: _NavItem(tab: _tabs[i], active: i == index, onTap: () => _select(i, visible))),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.active, required this.onTap});

  final _Tab tab;
  final bool active;
  final VoidCallback onTap;

  static const _idle = Color(0xFF8E9AAF);

  @override
  Widget build(BuildContext context) {
    final color = active ? tab.color : _idle;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            width: 42,
            height: 32,
            transform: active ? (Matrix4.translationValues(0, -2, 0)..scaleByDouble(1.1, 1.1, 1, 1)) : Matrix4.identity(),
            transformAlignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? tab.color.withValues(alpha: 0.15) : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(tab.icon, color: color, size: 22),
          ),
          const SizedBox(height: 2),
          Text(
            tab.label,
            style: TextStyle(fontSize: 11.5, fontWeight: active ? FontWeight.w700 : FontWeight.w600, color: color, letterSpacing: 0.2),
          ),
        ],
      ),
    );
  }
}
