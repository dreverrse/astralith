import 'package:flutter/material.dart';
import '../../../core/theme/astralith_colors.dart';
import '../../../core/theme/astralith_theme.dart';
import '../../../core/utils/haptics.dart';
import '../../../core/widgets/astralith_icon.dart';
import '../../../services/cosmic_rank_service.dart';

/// Compact Glowing Rank Badge displayed right underneath the User's Name on Home (replaces email).
class CosmicRankMiniPill extends StatelessWidget {
  const CosmicRankMiniPill({
    super.key,
    required this.progress,
    required this.languageCode,
    this.onTap,
  });

  final CosmicRankProgress progress;
  final String languageCode;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isId = languageCode == 'id';
    final tier = progress.tier;
    final streakText = progress.currentStreakDays > 0
        ? (isId
            ? '${progress.currentStreakDays}h streak'
            : '${progress.currentStreakDays}d streak')
        : (isId
            ? '${progress.totalTransactions} catat'
            : '${progress.totalTransactions} logs');

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    tier.primaryColor.withOpacity(0.22),
                    tier.secondaryColor.withOpacity(0.14),
                  ],
                ),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: tier.primaryColor.withOpacity(0.45),
                  width: 0.9,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AstralithIcon(
                    AwesomeIcon.sparkle,
                    size: 10,
                    color: tier.primaryColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    tier.title,
                    style: TextStyle(
                      color: tier.primaryColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                streakText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: progress.currentStreakDays > 0
                      ? AstralithColors.solarYellow
                      : AstralithColors.mutedDarkText,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Interactive Cosmic Rank Ladder Bottom Sheet (STARDUST -> SINGULARITY)
class CosmicRankSheet extends StatelessWidget {
  const CosmicRankSheet({
    super.key,
    required this.progress,
    required this.languageCode,
  });

  final CosmicRankProgress progress;
  final String languageCode;

  @override
  Widget build(BuildContext context) {
    final isId = languageCode == 'id';
    final tier = progress.tier;
    final next = progress.nextTier;
    final screenH = MediaQuery.sizeOf(context).height;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenH * 0.88,
          maxWidth: 520,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF191922), Color(0xFF0E0E13)],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(
              top: BorderSide(color: tier.primaryColor.withOpacity(0.35)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Pinned handle + header
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isId ? 'Peringkat Streak Astralith' : 'Astralith Cosmic Rank',
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          Material(
                            color: Colors.white.withOpacity(0.07),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () {
                                AstralithHaptics.light();
                                Navigator.of(context).pop();
                              },
                              child: const SizedBox(
                                width: 36,
                                height: 36,
                                child: Center(
                                  child: AstralithIcon(
                                    AwesomeIcon.closeCircle,
                                    size: 19,
                                    color: AstralithColors.mutedDarkText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: Colors.white.withOpacity(0.07)),

                Flexible(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Current Cosmic Medallion Hero Card
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Color.alphaBlend(
                                  tier.primaryColor.withOpacity(0.18),
                                  const Color(0xFF1E1E28),
                                ),
                                const Color(0xFF13131A),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: tier.primaryColor.withOpacity(0.40),
                            ),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      tier.primaryColor,
                                      tier.secondaryColor,
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: tier.primaryColor.withOpacity(0.35),
                                      blurRadius: 20,
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const AstralithIcon(
                                  AwesomeIcon.sparkle,
                                  size: 28,
                                  color: AstralithColors.obsidianBg,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                tier.title,
                                style: TextStyle(
                                  color: tier.primaryColor,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.6,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tier.subtitle(isId: isId),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 12.5,
                                ),
                              ),
                              const SizedBox(height: 16),

                              // 3 Mini Stat Pills
                              Row(
                                children: [
                                  Expanded(
                                    child: _RankStatTile(
                                      label: isId ? 'Streak Aktif' : 'Streak',
                                      value: isId
                                          ? '${progress.currentStreakDays} hr'
                                          : '${progress.currentStreakDays} d',
                                      color: AstralithColors.solarYellow,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _RankStatTile(
                                      label: isId ? 'Terpanjang' : 'Best',
                                      value: isId
                                          ? '${progress.longestStreakDays} hr'
                                          : '${progress.longestStreakDays} d',
                                      color: AstralithColors.mintEmerald,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _RankStatTile(
                                      label: isId ? 'Total Catat' : 'Logs',
                                      value: '${progress.totalTransactions}',
                                      color: AstralithColors.skyCyan,
                                    ),
                                  ),
                                ],
                              ),

                              if (next != null) ...[
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        isId
                                            ? 'Menuju ${next.title}'
                                            : 'Next: ${next.title}',
                                        style: const TextStyle(
                                          color: AstralithColors.pureWhite,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${(progress.progressToNext * 100).round()}%',
                                      style: AstralithTheme.numericStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: next.primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    height: 7,
                                    color: Colors.white.withOpacity(0.10),
                                    child: FractionallySizedBox(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: progress.progressToNext
                                          .clamp(0.04, 1.0),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              tier.primaryColor,
                                              next.primaryColor,
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  isId
                                      ? 'Capai ${next.requiredStreak} hari streak atau ${next.requiredTransactions} transaksi tercatat'
                                      : 'Reach ${next.requiredStreak}-day streak or ${next.requiredTransactions} logged transactions',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AstralithColors.mutedDarkText,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        const SizedBox(height: 18),

                        Text(
                          isId ? 'TINGKATAN RANK' : 'COSMIC LADDER',
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // All 7 Tiers
                        ...CosmicRankTier.values.map((t) {
                          final unlocked = t.index <= tier.index;
                          final isCurrent = t == tier;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: isCurrent
                                  ? t.primaryColor.withOpacity(0.12)
                                  : const Color(0xFF1A1A21),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isCurrent
                                    ? t.primaryColor.withOpacity(0.55)
                                    : Colors.white.withOpacity(0.07),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: unlocked
                                        ? t.primaryColor.withOpacity(0.20)
                                        : Colors.white.withOpacity(0.05),
                                  ),
                                  alignment: Alignment.center,
                                  child: AstralithIcon(
                                    unlocked
                                        ? AwesomeIcon.sparkle
                                        : AwesomeIcon.lock,
                                    size: 16,
                                    color: unlocked
                                        ? t.primaryColor
                                        : AstralithColors.mutedDarkText,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            t.title,
                                            style: TextStyle(
                                              color: unlocked
                                                  ? t.primaryColor
                                                  : Colors.white
                                                      .withOpacity(0.45),
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.7,
                                            ),
                                          ),
                                          if (isCurrent) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 6,
                                                vertical: 1.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: t.primaryColor,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                isId ? 'SAAT INI' : 'CURRENT',
                                                style: const TextStyle(
                                                  color: AstralithColors
                                                      .obsidianBg,
                                                  fontSize: 8.5,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        t == CosmicRankTier.stardust
                                            ? t.subtitle(isId: isId)
                                            : (isId
                                                ? '${t.requiredStreak} hari streak · atau ${t.requiredTransactions} transaksi'
                                                : '${t.requiredStreak}d streak · or ${t.requiredTransactions} logs'),
                                        style: const TextStyle(
                                          color: AstralithColors.mutedDarkText,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (unlocked)
                                  AstralithIcon(
                                    AwesomeIcon.tickCircle,
                                    size: 18,
                                    color: t.primaryColor,
                                  ),
                              ],
                            ),
                          );
                        }),
                      ],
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

class _RankStatTile extends StatelessWidget {
  const _RankStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AstralithTheme.numericStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
