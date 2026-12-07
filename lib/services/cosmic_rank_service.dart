import 'package:flutter/material.dart';
import '../core/theme/astralith_colors.dart';
import '../data/models/transaction_record.dart';

enum CosmicRankTier {
  stardust,
  nebula,
  celestia,
  nova,
  supernova,
  astralis,
  singularity;

  String get title => name.toUpperCase();

  String get iconAsset => 'assets/rank_icons/$name.png';

  int get requiredStreak => switch (this) {
        CosmicRankTier.stardust => 0,
        CosmicRankTier.nebula => 3,
        CosmicRankTier.celestia => 7,
        CosmicRankTier.nova => 14,
        CosmicRankTier.supernova => 30,
        CosmicRankTier.astralis => 60,
        CosmicRankTier.singularity => 100,
      };

  int get requiredTransactions => switch (this) {
        CosmicRankTier.stardust => 0,
        CosmicRankTier.nebula => 8,
        CosmicRankTier.celestia => 20,
        CosmicRankTier.nova => 45,
        CosmicRankTier.supernova => 90,
        CosmicRankTier.astralis => 180,
        CosmicRankTier.singularity => 350,
      };

  Color get primaryColor => switch (this) {
        CosmicRankTier.stardust => const Color(0xFFD8E3F4),
        CosmicRankTier.nebula => const Color(0xFFB96EFF),
        CosmicRankTier.celestia => const Color(0xFF5CE1FF),
        CosmicRankTier.nova => const Color(0xFFFFD166),
        CosmicRankTier.supernova => const Color(0xFFFF9E3D),
        CosmicRankTier.astralis => const Color(0xFFC68BFF),
        CosmicRankTier.singularity => const Color(0xFFFFE07A),
      };

  Color get secondaryColor => switch (this) {
        CosmicRankTier.stardust => const Color(0xFF8A9BB8),
        CosmicRankTier.nebula => const Color(0xFF6E2FE8),
        CosmicRankTier.celestia => const Color(0xFF2A7FFF),
        CosmicRankTier.nova => const Color(0xFF558BFF),
        CosmicRankTier.supernova => AstralithColors.novaCoral,
        CosmicRankTier.astralis => const Color(0xFFFFD470),
        CosmicRankTier.singularity => const Color(0xFF9E4BFF),
      };

  String subtitle({required bool isId}) => switch (this) {
        CosmicRankTier.stardust =>
          isId ? 'Awal perjalanan finansialmu' : 'Beginning of your journey',
        CosmicRankTier.nebula =>
          isId ? 'Kebiasaan mencatat mulai terbentuk' : 'Building daily rhythm',
        CosmicRankTier.celestia =>
          isId ? 'Konsisten mencatat setiap minggu' : 'Weekly discipline unlocked',
        CosmicRankTier.nova =>
          isId ? 'Kontrol arus kas makin tajam' : 'Sharp cashflow mastery',
        CosmicRankTier.supernova =>
          isId ? 'Disiplin tinggi sepanjang bulan' : 'Unstoppable monthly streak',
        CosmicRankTier.astralis =>
          isId ? 'Pengelola keuangan elit' : 'Elite wealth steward',
        CosmicRankTier.singularity =>
          isId ? 'Puncak tertinggi penguasaan finansial' : 'Peak financial mastery',
      };
}

class CosmicRankProgress {
  const CosmicRankProgress({
    required this.tier,
    required this.nextTier,
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.totalTransactions,
    required this.loggedToday,
    required this.progressToNext,
  });

  final CosmicRankTier tier;
  final CosmicRankTier? nextTier;
  final int currentStreakDays;
  final int longestStreakDays;
  final int totalTransactions;
  final bool loggedToday;
  final double progressToNext; // 0.0..1.0

  bool get isMaxRank => nextTier == null;
}

/// Computes Cosmic Streak Rank from recorded transactions (100% offline & deterministic):
/// STARDUST -> NEBULA -> CELESTIA -> NOVA -> SUPERNOVA -> ASTRALIS -> SINGULARITY
abstract final class CosmicRankService {
  static DateTime _dayOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static CosmicRankProgress evaluate(
    List<TransactionRecord> transactions, {
    DateTime? now,
  }) {
    final today = _dayOnly(now ?? DateTime.now());
    final uniqueDays = <DateTime>{};
    for (final tx in transactions) {
      uniqueDays.add(_dayOnly(tx.createdAt));
    }

    final sortedDays = uniqueDays.toList()..sort();
    final loggedToday = uniqueDays.contains(today);

    // Current consecutive daily streak (counts today, or yesterday if not logged yet today)
    int currentStreak = 0;
    DateTime cursor = loggedToday
        ? today
        : today.subtract(const Duration(days: 1));
    while (uniqueDays.contains(cursor)) {
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Longest historical consecutive streak
    int longestStreak = 0;
    int run = 0;
    DateTime? prev;
    for (final d in sortedDays) {
      if (prev != null && d.difference(prev).inDays == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > longestStreak) longestStreak = run;
      prev = d;
    }

    final totalTx = transactions.length;
    final bestStreakForRank =
        currentStreak > longestStreak ? currentStreak : longestStreak;

    // Determine highest unlocked tier (via streak OR transaction volume milestone)
    CosmicRankTier unlocked = CosmicRankTier.stardust;
    for (final t in CosmicRankTier.values) {
      if (bestStreakForRank >= t.requiredStreak ||
          totalTx >= t.requiredTransactions) {
        unlocked = t;
      }
    }

    final idx = unlocked.index;
    final nextTier = idx + 1 < CosmicRankTier.values.length
        ? CosmicRankTier.values[idx + 1]
        : null;

    double progress = 1.0;
    if (nextTier != null) {
      final streakBase = unlocked.requiredStreak;
      final streakGoal = nextTier.requiredStreak;
      final streakFrac = streakGoal > streakBase
          ? ((bestStreakForRank - streakBase) / (streakGoal - streakBase))
              .clamp(0.0, 1.0)
          : 0.0;

      final txBase = unlocked.requiredTransactions;
      final txGoal = nextTier.requiredTransactions;
      final txFrac = txGoal > txBase
          ? ((totalTx - txBase) / (txGoal - txBase)).clamp(0.0, 1.0)
          : 0.0;

      progress = streakFrac > txFrac ? streakFrac : txFrac;
    }

    return CosmicRankProgress(
      tier: unlocked,
      nextTier: nextTier,
      currentStreakDays: currentStreak,
      longestStreakDays: longestStreak,
      totalTransactions: totalTx,
      loggedToday: loggedToday,
      progressToNext: progress,
    );
  }
}
