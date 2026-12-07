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

class CosmicMission {
  const CosmicMission({
    required this.id,
    required this.titleId,
    required this.titleEn,
    required this.current,
    required this.target,
  });

  final String id;
  final String titleId;
  final String titleEn;
  final int current;
  final int target;

  bool get completed => current >= target;
  double get progress => target <= 0 ? 1.0 : (current / target).clamp(0.0, 1.0);
  String title({required bool isId}) => isId ? titleId : titleEn;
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
    this.shieldUsedThisMonth = false,
    this.shieldRemainingThisMonth = 1,
    this.weeklyMissions = const [],
  });

  final CosmicRankTier tier;
  final CosmicRankTier? nextTier;
  final int currentStreakDays;
  final int longestStreakDays;
  final int totalTransactions;
  final bool loggedToday;
  final double progressToNext; // 0.0..1.0
  final bool shieldUsedThisMonth;
  final int shieldRemainingThisMonth;
  final List<CosmicMission> weeklyMissions;

  bool get isMaxRank => nextTier == null;

  String shareSummary({required String userName, required bool isId}) {
    final completedMissions = weeklyMissions.where((m) => m.completed).length;
    if (isId) {
      return '✨ Rank Kosmik Astralith saya: ${tier.title}!\n'
          '👤 $userName\n'
          '🔥 Streak Aktif: $currentStreakDays hari (Terpanjang: $longestStreakDays hari)\n'
          '🧾 Total Transaksi Tercatat: $totalTransactions\n'
          '🛡️ Streak Shield: ${shieldRemainingThisMonth > 0 ? 'Siap ($shieldRemainingThisMonth×/bulan)' : 'Terpakai melindungi streak bulan ini'}\n'
          '🎯 Misi Mingguan: $completedMissions/${weeklyMissions.length} selesai\n'
          '#Astralith #KeuanganCerdas';
    }
    return '✨ My Astralith Cosmic Rank: ${tier.title}!\n'
        '👤 $userName\n'
        '🔥 Active Streak: $currentStreakDays days (Best: $longestStreakDays days)\n'
        '🧾 Total Logged Transactions: $totalTransactions\n'
        '🛡️ Streak Shield: ${shieldRemainingThisMonth > 0 ? 'Ready ($shieldRemainingThisMonth×/month)' : 'Used to protect streak this month'}\n'
        '🎯 Weekly Missions: $completedMissions/${weeklyMissions.length} completed\n'
        '#Astralith';
  }
}

/// Computes Cosmic Streak Rank, Monthly Streak Shield (1×/month auto-protection),
/// and Weekly Missions from recorded transactions (100% offline & deterministic):
/// STARDUST -> NEBULA -> CELESTIA -> NOVA -> SUPERNOVA -> ASTRALIS -> SINGULARITY
abstract final class CosmicRankService {
  static DateTime _dayOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static CosmicRankProgress evaluate(
    List<TransactionRecord> transactions, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final today = _dayOnly(ref);
    final uniqueDays = <DateTime>{};
    for (final tx in transactions) {
      uniqueDays.add(_dayOnly(tx.createdAt));
    }

    final sortedDays = uniqueDays.toList()..sort();
    final loggedToday = uniqueDays.contains(today);

    // Current consecutive daily streak with 1×/month automatic Streak Shield!
    // Allows bridging at most 1 missed day in the current month if the day before it was logged.
    int currentStreak = 0;
    bool shieldUsedThisMonth = false;
    DateTime cursor =
        loggedToday ? today : today.subtract(const Duration(days: 1));

    // If neither today nor yesterday was logged, check if 2 days ago was logged (yesterday protected by Shield!)
    if (!uniqueDays.contains(cursor)) {
      final twoDaysAgo = cursor.subtract(const Duration(days: 1));
      if (!loggedToday &&
          cursor.year == today.year &&
          cursor.month == today.month &&
          uniqueDays.contains(twoDaysAgo)) {
        shieldUsedThisMonth = true;
        cursor = twoDaysAgo;
      }
    }

    while (true) {
      if (uniqueDays.contains(cursor)) {
        currentStreak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else if (!shieldUsedThisMonth &&
          currentStreak > 0 &&
          cursor.year == today.year &&
          cursor.month == today.month &&
          uniqueDays.contains(cursor.subtract(const Duration(days: 1)))) {
        // Automatic 1×/month Streak Shield bridges a single missed day!
        shieldUsedThisMonth = true;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }

    // Longest historical consecutive streak (also honoring 1 shielded single-day gap per month)
    int longestStreak = 0;
    int run = 0;
    DateTime? prev;
    final usedShieldMonths = <String>{};
    for (final d in sortedDays) {
      if (prev != null) {
        final diff = d.difference(prev).inDays;
        if (diff == 1) {
          run++;
        } else if (diff == 2) {
          final gapDay = prev.add(const Duration(days: 1));
          final monthKey = '${gapDay.year}-${gapDay.month}';
          if (!usedShieldMonths.contains(monthKey)) {
            usedShieldMonths.add(monthKey);
            run++;
          } else {
            run = 1;
          }
        } else {
          run = 1;
        }
      } else {
        run = 1;
      }
      if (run > longestStreak) longestStreak = run;
      prev = d;
    }

    // Weekly Missions (Monday 00:00 -> Sunday 23:59 of current week)
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = monday.add(const Duration(days: 7));
    final weekTxs = transactions.where((tx) {
      final d = _dayOnly(tx.createdAt);
      return !d.isBefore(monday) && d.isBefore(weekEnd);
    }).toList();
    final weekDaysLogged = weekTxs.map((t) => _dayOnly(t.createdAt)).toSet().length;
    final weekCategories = weekTxs.map((t) => t.category).toSet().length;

    final weeklyMissions = <CosmicMission>[
      CosmicMission(
        id: 'week_days',
        titleId: 'Catat di 5 hari berbeda minggu ini',
        titleEn: 'Log on 5 different days this week',
        current: weekDaysLogged,
        target: 5,
      ),
      CosmicMission(
        id: 'week_logs',
        titleId: 'Catat minimal 10 transaksi minggu ini',
        titleEn: 'Log at least 10 transactions this week',
        current: weekTxs.length,
        target: 10,
      ),
      CosmicMission(
        id: 'week_cats',
        titleId: 'Kelompokkan minimal 3 kategori rapi',
        titleEn: 'Organize at least 3 spending categories',
        current: weekCategories,
        target: 3,
      ),
    ];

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
      shieldUsedThisMonth: shieldUsedThisMonth,
      shieldRemainingThisMonth: shieldUsedThisMonth ? 0 : 1,
      weeklyMissions: weeklyMissions,
    );
  }
}
