import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/ui/avatar.dart';
import '../../shared/ui/bs.dart';
import '../../shared/ui/common.dart';
import '../../shared/ui/page_header.dart';
import '../auth/state/auth_controller.dart';
import '../learning/data/learning_providers.dart';
import 'profile_data.dart';
import 'profile_sheets.dart';

const pinkDark = Color(0xFFBE185D);

String thousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

/// Profile tab: port of the Ionic `student-profile` page.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static const _menu = [
    (ProfileSheet.personalInfo, 'Personal Info', Icons.badge_outlined),
    (ProfileSheet.certificates, 'Certificates', Icons.workspace_premium_outlined),
    (ProfileSheet.stats, 'My Stats', Icons.trending_up),
    (ProfileSheet.security, 'Password & Account', Icons.lock_outline),
    (ProfileSheet.help, 'Help & Support', Icons.help_outline),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth is SignedIn ? auth.user : null;
    final data = ref.watch(profileDataProvider);
    final name = user?.name ?? '';
    final role = user == null ? 'மாணவர்' : (user.role == 'student' ? 'மாணவர்' : (user.role.isEmpty ? 'பயனர்' : user.role));

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      body: Column(
        children: [
          PageHeader(
            theme: HeaderTheme.pink,
            title: 'Profile',
            icon: Icons.account_circle,
            onBack: () => context.go('/home'),
            backColor: pinkDark,
            backBackground: const Color(0x1ABE185D),
            trailing: const Icon(Icons.settings, color: Colors.white, size: 22),
          ),
          Expanded(
            child: data.isLoading && !data.hasValue
                ? const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LoadingBlock(message: 'Loading profile...', color: Bs.primary),
                  )
                : RefreshIndicator(
                    onRefresh: () => ref.refresh(dashboardProvider.future),
                    child: _body(context, ref, data.value ?? const ProfileData(), name, role, user?.avatar),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, ProfileData d, String name, String role, String? avatar) {
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
      children: [
        // Identity card
        Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: shadowSm),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  UserAvatar(avatar: avatar, name: name, size: 85, borderColor: Bs.light, borderWidth: 3, letterColor: pinkDark),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: EditDot(size: 28, onTap: () => openProfileSheet(context, ProfileSheet.personalInfo)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(name.isEmpty ? 'மாணவர்' : name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 20, color: Bs.dark)),
              const SizedBox(height: 4),
              Text(role, style: const TextStyle(fontSize: 13, color: Bs.muted)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: d.xpPoints > 0 ? Bs.warningSubtle : Bs.light,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0x80FDCB6E)),
                ),
                child: Text(
                  d.xpPoints > 0 ? '⭐ ${thousands(d.xpPoints)} XP' : '⭐ 0 XP — Start learning!',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: d.xpPoints > 0 ? FontWeight.w700 : FontWeight.w600,
                    color: d.xpPoints > 0 ? Bs.warningEmphasis : Bs.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Achievements
        _card(
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Achievements', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark))),
                  Text('${d.badges.length} Earned', style: const TextStyle(fontSize: 13, color: Bs.muted)),
                ],
              ),
              const SizedBox(height: 16),
              if (d.badges.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Icon(Icons.emoji_events_outlined, size: 40, color: Color(0x4D6C757D)),
                      SizedBox(height: 8),
                      Text('Complete chapters to earn badges!', style: TextStyle(fontSize: 13, color: Bs.muted)),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 92,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: d.badges.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) => _AchievementChip(badge: d.badges[i], onTap: () => showBadgeShowcase(context, d.badges[i])),
                  ),
                ),
            ],
          ),
        ),
        // Quick stats
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Quick Stats', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Bs.dark)),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(child: _quickStat('${d.streakDays}', '🔥 Streak', Bs.primary)),
                  const SizedBox(width: 8),
                  Expanded(child: _quickStat('${d.completion}%', '📚 Done', Bs.success)),
                  const SizedBox(width: 8),
                  Expanded(child: _quickStat('${d.accuracy}%', '🎯 Accuracy', Bs.warning)),
                ],
              ),
            ],
          ),
        ),
        // Menu
        Container(
          margin: const EdgeInsets.only(bottom: 24),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: shadowSm),
          child: Column(
            children: [
              for (var i = 0; i < _menu.length; i++) ...[
                if (i > 0) const Divider(height: 1, color: Color(0x0D000000)),
                Material(
                  color: Colors.white,
                  child: InkWell(
                    onTap: () => openProfileSheet(context, _menu[i].$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Row(
                        children: [
                          Icon(_menu[i].$3, color: Bs.primary, size: 22),
                          const SizedBox(width: 16),
                          Expanded(child: Text(_menu[i].$2, style: const TextStyle(fontWeight: FontWeight.w600, color: Bs.dark, fontSize: 15))),
                          const Icon(Icons.chevron_right, color: Bs.muted, size: 18),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Logout
        OutlinedButton.icon(
          onPressed: () => ref.read(authControllerProvider.notifier).logout(),
          icon: const Icon(Icons.logout, size: 18),
          label: const Text('Log Out', style: TextStyle(fontWeight: FontWeight.w700)),
          style: OutlinedButton.styleFrom(
            foregroundColor: Bs.danger,
            side: const BorderSide(color: Bs.danger),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ],
    );
  }

  Widget _card({required Widget child}) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: shadowSm),
        child: child,
      );

  Widget _quickStat(String value, String label, Color color) => Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 20)),
            Text(label, style: const TextStyle(fontSize: 11.2, color: Bs.muted)),
          ],
        ),
      );
}

/// Round blue pencil button on the avatar.
class EditDot extends StatelessWidget {
  const EditDot({super.key, required this.onTap, this.size = 28, this.icon = Icons.edit, this.color = Bs.primary});

  final VoidCallback onTap;
  final double size;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 2)),
      elevation: 1,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(dimension: size, child: Icon(icon, color: Colors.white, size: size * 0.42)),
      ),
    );
  }
}

class _AchievementChip extends StatefulWidget {
  const _AchievementChip({required this.badge, required this.onTap});

  final BadgeDetail badge;
  final VoidCallback onTap;

  @override
  State<_AchievementChip> createState() => _AchievementChipState();
}

class _AchievementChipState extends State<_AchievementChip> with SingleTickerProviderStateMixin {
  late final _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: widget.onTap,
      scale: 1.07,
      child: Container(
        constraints: const BoxConstraints(minWidth: 90, maxWidth: 110),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: widget.badge.bg.withValues(alpha: 0x18 / 255),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x08000000)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _bounce,
              builder: (_, child) {
                final v = _bounce.value;
                final dy = v < 0.45 ? -5 * Curves.easeInOut.transform(v / 0.45) : -5 * (1 - Curves.easeInOut.transform((v - 0.45) / 0.55));
                return Transform.translate(offset: Offset(0, dy), child: child);
              },
              child: Text(widget.badge.icon, style: const TextStyle(fontSize: 24)),
            ),
            const SizedBox(height: 4),
            Text(
              widget.badge.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.9, height: 1.1, fontWeight: FontWeight.w600, color: Bs.dark),
            ),
          ],
        ),
      ),
    );
  }
}

/// The "achievement unlocked" showcase dialog, with confetti.
Future<void> showBadgeShowcase(BuildContext context, BadgeDetail badge) {
  fireConfetti(
    context,
    origin: Alignment.center,
    particles: 120,
    colors: const [Color(0xFFF59E0B), Color(0xFF10B981), Color(0xFF6366F1), Color(0xFFEC4899), Color(0xFF3B82F6)],
  );
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0x66000000),
    transitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (ctx, _, _) => _BadgeShowcase(badge: badge),
    transitionBuilder: (_, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: const Cubic(0.34, 1.56, 0.64, 1));
      return FadeTransition(
        opacity: anim,
        child: AnimatedBuilder(
          animation: curved,
          builder: (_, c) => Transform.translate(
            offset: Offset(0, 30 * (1 - curved.value)),
            child: Transform.scale(scale: 0.72 + 0.28 * curved.value, child: c),
          ),
          child: child,
        ),
      );
    },
  );
}

class _BadgeShowcase extends StatefulWidget {
  const _BadgeShowcase({required this.badge});

  final BadgeDetail badge;

  @override
  State<_BadgeShowcase> createState() => _BadgeShowcaseState();
}

class _BadgeShowcaseState extends State<_BadgeShowcase> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Widget _halo(double size, double alpha, double phase) => AnimatedBuilder(
        animation: _pulse,
        builder: (_, _) {
          final t = (_pulse.value + phase) % 1;
          final k = (1 - (2 * t - 1).abs()); // 0 → 1 → 0
          return Transform.scale(
            scale: 1 + 0.15 * k,
            child: Opacity(
              opacity: 0.8 - 0.45 * k,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(shape: BoxShape.circle, color: widget.badge.bg.withValues(alpha: alpha)),
              ),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final b = widget.badge;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 380),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: Bs.warning, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 50, offset: Offset(0, 20))],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(0, -0.6),
                          radius: 0.9,
                          colors: [b.bg.withValues(alpha: 0x25 / 255), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 130,
                        height: 130,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            _halo(130, 0x20 / 255, 0),
                            _halo(100, 0x30 / 255, 0.25),
                            Container(
                              width: 78,
                              height: 78,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: b.bg.withValues(alpha: 0x22 / 255),
                                border: Border.all(color: const Color(0x99FFFFFF), width: 3),
                                boxShadow: shadowMd,
                              ),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0.4, end: 1),
                                duration: const Duration(milliseconds: 600),
                                curve: const Cubic(0.34, 1.56, 0.64, 1),
                                builder: (_, v, c) => Transform.scale(scale: v, child: c),
                                child: Text(b.icon, style: const TextStyle(fontSize: 44, height: 1)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: Bs.successSubtle,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Bs.success.withValues(alpha: 0.25)),
                          boxShadow: shadowSm,
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified, size: 14, color: Bs.success),
                            SizedBox(width: 4),
                            Text('ACHIEVEMENT UNLOCKED',
                                style: TextStyle(color: Bs.success, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0.6)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(b.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24, color: Bs.dark)),
                      const SizedBox(height: 4),
                      Text(b.description, textAlign: TextAlign.center, style: const TextStyle(color: Bs.secondary, fontSize: 14, height: 1.5)),
                      const SizedBox(height: 16),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)]),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFFCD34D)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('🌟', style: TextStyle(fontSize: 32)),
                            const SizedBox(width: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('XP EARNED',
                                    style: TextStyle(fontSize: 10, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
                                Text('+${b.xp} XP', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF78350F))),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Pressable(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)]),
                            borderRadius: BorderRadius.circular(30),
                            boxShadow: const [BoxShadow(color: Color(0x66F59E0B), blurRadius: 16, offset: Offset(0, 4))],
                          ),
                          child: const Text('Awesome! 🎉',
                              textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Color(0xFF1C1917))),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Bs.light,
                    shape: const CircleBorder(),
                    elevation: 1,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox.square(dimension: 36, child: Icon(Icons.close, size: 16)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
