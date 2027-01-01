import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/open_ui_motion.dart';
import '../../../data/models/transaction_record.dart';
import '../../../services/cosmic_rank_service.dart';

/// Custom Duolingo-inspired living 3-layer flame with smooth sway, pulse & rising ember sparks.
class AnimatedDuolingoFlame extends StatefulWidget {
  const AnimatedDuolingoFlame({
    super.key,
    required this.size,
    required this.isLit,
    this.showGlow = true,
  });

  final double size;
  final bool isLit;
  final bool showGlow;

  @override
  State<AnimatedDuolingoFlame> createState() => _AnimatedDuolingoFlameState();
}

class _AnimatedDuolingoFlameState extends State<AnimatedDuolingoFlame>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.isLit ? 1850 : 2800),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant AnimatedDuolingoFlame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isLit != widget.isLit) {
      _ctrl.duration = Duration(milliseconds: widget.isLit ? 1850 : 2800);
      if (_ctrl.isAnimating) {
        _ctrl.repeat();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        final t = _ctrl.value;
        final pulse = widget.isLit
            ? 1.0 + 0.055 * math.sin(t * math.pi * 2)
            : 1.0 + 0.025 * math.sin(t * math.pi * 2);
        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (widget.showGlow && widget.isLit)
                Container(
                  width: widget.size * (0.94 + 0.14 * math.sin(t * math.pi * 2)),
                  height:
                      widget.size * (0.94 + 0.14 * math.sin(t * math.pi * 2)),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFFF8A00)
                            .withOpacity(p.isDark ? 0.34 : 0.26),
                        const Color(0xFFFF5A00).withOpacity(0.0),
                      ],
                    ),
                  ),
                ),
              Transform.scale(
                scale: pulse,
                alignment: Alignment.bottomCenter,
                child: CustomPaint(
                  size: Size(widget.size, widget.size),
                  painter: _DuolingoFlamePainter(
                    phase: t,
                    isLit: widget.isLit,
                    isDark: p.isDark,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DuolingoFlamePainter extends CustomPainter {
  const _DuolingoFlamePainter({
    required this.phase,
    required this.isLit,
    required this.isDark,
  });

  final double phase;
  final bool isLit;
  final bool isDark;

  Path _buildFlamePath(
    Size s, {
    required double scaleX,
    required double scaleY,
    required double sway,
    required double baseYOffset,
  }) {
    final cx = s.width * 0.5;
    final bottom = s.height * (0.90 - baseYOffset);
    final top = bottom - (s.height * 0.78 * scaleY);
    final halfW = s.width * 0.34 * scaleX;
    final tipX = cx + sway;

    final path = Path()
      ..moveTo(cx, bottom)
      // Left rounded belly curving smoothly up toward swaying flame tip
      ..cubicTo(
        cx - halfW * 1.15,
        bottom - (bottom - top) * 0.08,
        cx - halfW * 1.18,
        bottom - (bottom - top) * 0.58,
        tipX - halfW * 0.14,
        top + (bottom - top) * 0.12,
      )
      // Pointed organic Duolingo peak
      ..quadraticBezierTo(
        tipX,
        top - (bottom - top) * 0.04,
        tipX + halfW * 0.22,
        top + (bottom - top) * 0.22,
      )
      // Subtle right shoulder tongue
      ..quadraticBezierTo(
        cx + halfW * 0.78,
        bottom - (bottom - top) * 0.68,
        cx + halfW * 0.94,
        bottom - (bottom - top) * 0.42,
      )
      // Right belly back down to base
      ..cubicTo(
        cx + halfW * 1.08,
        bottom - (bottom - top) * 0.18,
        cx + halfW * 0.72,
        bottom,
        cx,
        bottom,
      )
      ..close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final wave1 = math.sin(phase * math.pi * 2);
    final wave2 = math.cos(phase * math.pi * 4);
    final swayOuter = size.width * (isLit ? 0.055 : 0.018) * wave1;
    final swayMid = size.width * (isLit ? 0.042 : 0.012) * -wave2;
    final swayInner = size.width * (isLit ? 0.025 : 0.008) * wave1;

    final rect = Offset.zero & size;

    // 1. Outer flame layer
    final outerColors = isLit
        ? const [Color(0xFFFF3D00), Color(0xFFFF7A00), Color(0xFFFF9E00)]
        : (isDark
            ? const [Color(0xFF474852), Color(0xFF5D5E6B), Color(0xFF717382)]
            : const [Color(0xFFB5B8C4), Color(0xFFC8CBD6), Color(0xFFD7DAE3)]);
    final outerPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: outerColors,
      ).createShader(rect);
    canvas.drawPath(
      _buildFlamePath(
        size,
        scaleX: 1.0,
        scaleY: 1.0 + (isLit ? 0.04 * wave2 : 0.0),
        sway: swayOuter,
        baseYOffset: 0.0,
      ),
      outerPaint,
    );

    // 2. Mid bright orange flame layer
    final midColors = isLit
        ? const [Color(0xFFFF8C00), Color(0xFFFFB703)]
        : (isDark
            ? const [Color(0xFF636574), Color(0xFF7B7E8F)]
            : const [Color(0xFFCFD2DC), Color(0xFFE1E3EB)]);
    final midPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: midColors,
      ).createShader(rect);
    canvas.drawPath(
      _buildFlamePath(
        size,
        scaleX: 0.68,
        scaleY: 0.72 + (isLit ? 0.04 * wave1 : 0.0),
        sway: swayMid,
        baseYOffset: 0.03,
      ),
      midPaint,
    );

    // 3. Hot golden inner core
    final innerColors = isLit
        ? const [Color(0xFFFFDD33), Color(0xFFFFF6B3)]
        : (isDark
            ? const [Color(0xFF838699), Color(0xFF979AB0)]
            : const [Color(0xFFE4E6EE), Color(0xFFF3F4F8)]);
    final innerPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: innerColors,
      ).createShader(rect);
    canvas.drawPath(
      _buildFlamePath(
        size,
        scaleX: 0.38,
        scaleY: 0.42,
        sway: swayInner,
        baseYOffset: 0.05,
      ),
      innerPaint,
    );

    // 4. Tiny rising Duolingo-style ember sparks when streak is lit
    if (isLit) {
      final spark1T = (phase + 0.15) % 1.0;
      final spark2T = (phase + 0.62) % 1.0;
      _drawSpark(
        canvas,
        size,
        t: spark1T,
        xBase: size.width * 0.34,
        drift: -size.width * 0.08,
        radius: size.width * 0.048,
      );
      _drawSpark(
        canvas,
        size,
        t: spark2T,
        xBase: size.width * 0.68,
        drift: size.width * 0.07,
        radius: size.width * 0.038,
      );
    }
  }

  void _drawSpark(
    Canvas canvas,
    Size size, {
    required double t,
    required double xBase,
    required double drift,
    required double radius,
  }) {
    final opacity = math.sin(t * math.pi).clamp(0.0, 1.0);
    if (opacity <= 0.02) return;
    final x = xBase + drift * t + math.sin(t * math.pi * 2) * size.width * 0.03;
    final y = size.height * (0.42 - 0.38 * t);
    final r = radius * (1.0 - 0.35 * t);
    canvas.drawCircle(
      Offset(x, y),
      r,
      Paint()..color = const Color(0xFFFFC300).withOpacity(opacity * 0.9),
    );
  }

  @override
  bool shouldRepaint(covariant _DuolingoFlamePainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.isLit != isLit ||
      oldDelegate.isDark != isDark;
}

/// Compact Duolingo-style Animated Streak Bar replacing the Home overview filter tags.
class DuolingoStreakBar extends StatelessWidget {
  const DuolingoStreakBar({
    super.key,
    required this.transactions,
    required this.isId,
    required this.onLogToday,
  });

  final List<TransactionRecord> transactions;
  final bool isId;
  final VoidCallback onLogToday;

  static Set<DateTime> _loggedDaySet(List<TransactionRecord> txs) {
    return {
      for (final tx in txs)
        DateTime(tx.createdAt.year, tx.createdAt.month, tx.createdAt.day),
    };
  }

  static List<({String label, DateTime date, bool logged, bool isToday})>
      _currentWeekDays(Set<DateTime> loggedDays, bool isId) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Monday = 1 .. Sunday = 7
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final letters = isId
        ? const ['S', 'S', 'R', 'K', 'J', 'S', 'M']
        : const ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return List.generate(7, (i) {
      final d = monday.add(Duration(days: i));
      return (
        label: letters[i],
        date: d,
        logged: loggedDays.contains(d),
        isToday: d == today,
      );
    });
  }

  void _openDetailSheet(
    BuildContext context,
    CosmicRankProgress progress,
    List<({String label, DateTime date, bool logged, bool isToday})> weekDays,
  ) {
    AstralithHaptics.light();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DuolingoStreakDetailSheet(
        progress: progress,
        weekDays: weekDays,
        isId: isId,
        onLogToday: onLogToday,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final progress = CosmicRankService.evaluate(transactions);
    final loggedDays = _loggedDaySet(transactions);
    final weekDays = _currentWeekDays(loggedDays, isId);
    final isLit = progress.loggedToday;
    final streak = progress.currentStreakDays;

    const flameOrange = Color(0xFFFF7A00);
    const flameGold = Color(0xFFFFB703);

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => _openDetailSheet(context, progress, weekDays),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: isLit
                ? LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      flameOrange.withOpacity(p.isDark ? 0.14 : 0.09),
                      p.surface,
                    ],
                  )
                : null,
            border: Border.all(
              color: isLit
                  ? flameOrange.withOpacity(p.isDark ? 0.36 : 0.28)
                  : p.border,
            ),
            boxShadow: p.cardShadow,
          ),
          child: Row(
            children: [
              // Animated Duolingo Flame
              AnimatedDuolingoFlame(
                size: 38,
                isLit: isLit,
              ),
              const SizedBox(width: 10),

              // Streak title & status
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.85, end: 1.0),
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.elasticOut,
                          key: ValueKey('streak_pop_$streak'),
                          builder: (_, scale, child) =>
                              Transform.scale(scale: scale, child: child),
                          child: streak > 0
                              ? Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    OpenUiRollingText(
                                      text: '$streak',
                                      goingUp: true,
                                      duration:
                                          const Duration(milliseconds: 320),
                                      style: AstralithTheme.displayStyle(
                                        color: isLit ? flameOrange : p.ink,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    Text(
                                      isId ? ' Hari Streak' : ' Day Streak',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AstralithTheme.displayStyle(
                                        color: isLit ? flameOrange : p.ink,
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ],
                                )
                              : Text(
                                  isId ? 'Mulai Streak' : 'Start Streak',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AstralithTheme.displayStyle(
                                    color: p.ink,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      isLit
                          ? (isId
                              ? 'Api menyala! · Rekor ${progress.longestStreakDays} hr'
                              : 'Lit today! · Best ${progress.longestStreakDays}d')
                          : (isId
                              ? 'Catat hari ini biar api menyala!'
                              : 'Log today to ignite your flame!'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.inkSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // Compact 7-Day Duolingo Flame Dots (Mon..Sun)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: weekDays.map((d) {
                  return Padding(
                    padding: const EdgeInsets.only(left: 3.5),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          width: 17,
                          height: 17,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: d.logged
                                ? const LinearGradient(
                                    begin: Alignment.bottomLeft,
                                    end: Alignment.topRight,
                                    colors: [flameOrange, flameGold],
                                  )
                                : null,
                            color: d.logged ? null : p.surfaceElevated,
                            border: d.isToday
                                ? Border.all(
                                    color: d.logged
                                        ? Colors.white.withOpacity(0.85)
                                        : flameOrange.withOpacity(0.75),
                                    width: 1.6,
                                  )
                                : (d.logged
                                    ? null
                                    : Border.all(color: p.border, width: 0.9)),
                            boxShadow: d.logged
                                ? [
                                    BoxShadow(
                                      color: flameOrange.withOpacity(0.32),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: d.logged
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 11,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          d.label,
                          style: TextStyle(
                            color: d.isToday
                                ? (isLit ? flameOrange : p.ink)
                                : p.inkTertiary,
                            fontSize: 9,
                            fontWeight:
                                d.isToday ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DuolingoStreakDetailSheet extends StatelessWidget {
  const _DuolingoStreakDetailSheet({
    required this.progress,
    required this.weekDays,
    required this.isId,
    required this.onLogToday,
  });

  final CosmicRankProgress progress;
  final List<({String label, DateTime date, bool logged, bool isToday})>
      weekDays;
  final bool isId;
  final VoidCallback onLogToday;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    final isLit = progress.loggedToday;
    const flameOrange = Color(0xFFFF7A00);
    const flameGold = Color(0xFFFFB703);

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        MediaQuery.of(context).padding.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: p.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Big Animated Duolingo Flame Hero
          Center(
            child: AnimatedDuolingoFlame(
              size: 88,
              isLit: isLit,
            ),
          ),
          const SizedBox(height: 8),

          // Animated Count-up Streak Number
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(
                begin: 0,
                end: progress.currentStreakDays.toDouble(),
              ),
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (_, val, __) => Text(
                '${val.round()}',
                style: AstralithTheme.numericStyle(
                  fontSize: 44,
                  fontWeight: FontWeight.w800,
                  color: isLit ? flameOrange : p.ink,
                ),
              ),
            ),
          ),
          Center(
            child: Text(
              isId ? 'Hari Streak Aktif' : 'Active Day Streak',
              style: AstralithTheme.displayStyle(
                color: p.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              isLit
                  ? (isId
                      ? 'Mantap! Catatan transaksi hari ini sudah menyalakan apimu.'
                      : 'Awesome! Today\'s activity kept your flame burning.')
                  : (isId
                      ? 'Catat 1 transaksi hari ini supaya apimu menyala dan streak berlanjut!'
                      : 'Log 1 transaction today to ignite your flame and extend your streak!'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.inkSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
          ),

          const SizedBox(height: 18),

          // 7-Day Full Week Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            decoration: BoxDecoration(
              color: p.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: weekDays.map((d) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: d.logged
                            ? const LinearGradient(
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                                colors: [flameOrange, flameGold],
                              )
                            : null,
                        color: d.logged ? null : p.surface,
                        border: d.isToday
                            ? Border.all(
                                color: d.logged ? Colors.white : flameOrange,
                                width: 2,
                              )
                            : (d.logged
                                ? null
                                : Border.all(color: p.borderStrong)),
                      ),
                      alignment: Alignment.center,
                      child: d.logged
                          ? const Icon(
                              Icons.local_fire_department_rounded,
                              size: 16,
                              color: Colors.white,
                            )
                          : Text(
                              '${d.date.day}',
                              style: TextStyle(
                                color: d.isToday ? flameOrange : p.inkTertiary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      d.label,
                      style: TextStyle(
                        color: d.isToday ? p.ink : p.inkSecondary,
                        fontSize: 11,
                        fontWeight:
                            d.isToday ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 12),

          // Best Record & Monthly Streak Shield
          Row(
            children: [
              Expanded(
                child: _StreakStatBox(
                  label: isId ? 'Rekor Terpanjang' : 'Longest Streak',
                  value: isId
                      ? '${progress.longestStreakDays} hari'
                      : '${progress.longestStreakDays} days',
                  accent: flameOrange,
                  palette: p,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StreakStatBox(
                  label: 'Streak Shield',
                  value: progress.shieldRemainingThisMonth > 0
                      ? (isId ? 'Siap (1×/bln)' : 'Ready (1×/mo)')
                      : (isId ? 'Terpakai bln ini' : 'Used this mo'),
                  accent: AstralithColors.skyCyan,
                  palette: p,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          if (!isLit)
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                onLogToday();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: flameOrange,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                isId ? 'Nyalakan Streak Hari Ini' : 'Ignite Today\'s Streak',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: p.pillActiveBg,
                foregroundColor: p.pillActiveInk,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                isId ? 'Lanjutkan' : 'Keep Going',
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StreakStatBox extends StatelessWidget {
  const _StreakStatBox({
    required this.label,
    required this.value,
    required this.accent,
    required this.palette,
  });

  final String label;
  final String value;
  final Color accent;
  final AstralithPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.inkSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AstralithTheme.numericStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }
}
