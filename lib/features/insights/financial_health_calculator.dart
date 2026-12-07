import 'dart:math' as math;

enum FinancialHealthGrade { excellent, healthy, caution, critical }

class FinancialHealthMetrics {
  const FinancialHealthMetrics({
    required this.score,
    required this.grade,
    required this.cashflowPoints,
    required this.budgetPoints,
    required this.debtPoints,
    required this.reservePoints,
    required this.safeToSpendPerDay,
    required this.remainingSafePool,
    required this.projectedMonthEndSpend,
    required this.dailyAverageSpend,
    required this.savingsRatePercent,
    required this.daysElapsed,
    required this.daysRemaining,
    required this.daysInMonth,
    required this.unpaidBillsThisMonth,
    required this.hasBudgetLimit,
    required this.isStarterState,
  });

  final int score; // 0..100
  final FinancialHealthGrade grade;
  final int cashflowPoints; // max 35
  final int budgetPoints; // max 25
  final int debtPoints; // max 20
  final int reservePoints; // max 20

  final double safeToSpendPerDay;
  final double remainingSafePool;
  final double projectedMonthEndSpend;
  final double dailyAverageSpend;
  final double? savingsRatePercent; // null if no income logged this month
  final int daysElapsed;
  final int daysRemaining; // inclusive of today
  final int daysInMonth;
  final double unpaidBillsThisMonth;
  final bool hasBudgetLimit;
  final bool isStarterState;

  String gradeLabel({required bool isId}) => switch (grade) {
        FinancialHealthGrade.excellent => isId ? 'Sangat Sehat' : 'Excellent',
        FinancialHealthGrade.healthy => isId ? 'Stabil' : 'Healthy',
        FinancialHealthGrade.caution => isId ? 'Perlu Rem' : 'Watch Pace',
        FinancialHealthGrade.critical => isId ? 'Waspada' : 'Tight Budget',
      };

  String smartTip({required bool isId, required String formattedSafeDaily}) {
    if (isStarterState) {
      return isId
          ? 'Mulai catat transaksi di Beranda agar skor kesehatan & batas aman harian terhitung otomatis.'
          : 'Start logging transactions on Home to unlock your live financial health score & daily safe limit.';
    }
    if (grade == FinancialHealthGrade.critical) {
      return isId
          ? 'Pengeluaran mendekati atau melewati batas aman. Kurangi belanja non-esensial dulu sampai akhir bulan.'
          : 'Spending is near or above your safe limit. Hold off on non-essential expenses for the rest of the month.';
    }
    if (grade == FinancialHealthGrade.caution) {
      return isId
          ? 'Jaga pengeluaran maksimal $formattedSafeDaily/hari agar sisa bulan & tagihan rutin tetap aman.'
          : 'Keep daily spending under $formattedSafeDaily/day so bills and month-end goals stay on track.';
    }
    if (savingsRatePercent != null && savingsRatePercent! >= 25) {
      final pct = savingsRatePercent!.round();
      return isId
          ? 'Rasio tabungan bulan ini $pct% — sangat kuat! Aman belanja hingga $formattedSafeDaily/hari.'
          : 'Your savings rate is $pct% this month — strong cushion! Safe to spend up to $formattedSafeDaily/day.';
    }
    return isId
        ? 'Kondisi keuangan stabil. Batas aman jajan hari ini sekitar $formattedSafeDaily/hari ($daysRemaining hari lagi).'
        : 'Finances are steady. Your safe daily spend is about $formattedSafeDaily/day ($daysRemaining days left).';
  }
}

/// Pure, 100% offline Financial Health Score & Safe-to-Spend Calculator (v2.4.0)
abstract final class FinancialHealthCalculator {
  static int daysInCalendarMonth(int year, int month) {
    final firstOfNext =
        month == 12 ? DateTime(year + 1, 1, 1) : DateTime(year, month + 1, 1);
    return firstOfNext.subtract(const Duration(days: 1)).day;
  }

  static FinancialHealthMetrics compute({
    required double monthlyIncome,
    required double monthlySpending,
    required double totalActiveBalance,
    required double totalMonthlyBudget,
    required double totalPayableRemaining,
    required double totalSavingsSaved,
    required double unpaidBillsThisMonth,
    DateTime? now,
  }) {
    final dt = now ?? DateTime.now();
    final daysInMonth = daysInCalendarMonth(dt.year, dt.month);
    final daysElapsed = dt.day.clamp(1, daysInMonth);
    final daysRemaining = math.max(1, daysInMonth - daysElapsed + 1);

    final isStarter = monthlyIncome <= 0 &&
        monthlySpending <= 0 &&
        totalActiveBalance <= 0 &&
        totalPayableRemaining <= 0;

    if (isStarter) {
      return FinancialHealthMetrics(
        score: 75,
        grade: FinancialHealthGrade.healthy,
        cashflowPoints: 26,
        budgetPoints: 19,
        debtPoints: 20,
        reservePoints: 10,
        safeToSpendPerDay: 0,
        remainingSafePool: 0,
        projectedMonthEndSpend: 0,
        dailyAverageSpend: 0,
        savingsRatePercent: null,
        daysElapsed: daysElapsed,
        daysRemaining: daysRemaining,
        daysInMonth: daysInMonth,
        unpaidBillsThisMonth: 0,
        hasBudgetLimit: totalMonthlyBudget > 0,
        isStarterState: true,
      );
    }

    // 1. Cashflow & Savings Rate Pillar (0..35 pts)
    double? savingsRate;
    int cashflowPoints;
    if (monthlyIncome > 0) {
      savingsRate =
          (((monthlyIncome - monthlySpending) / monthlyIncome) * 100.0)
              .clamp(-100.0, 100.0);
      if (savingsRate >= 30) {
        cashflowPoints = 35;
      } else if (savingsRate >= 20) {
        cashflowPoints = (30 + ((savingsRate - 20) / 10) * 5).round();
      } else if (savingsRate >= 0) {
        cashflowPoints = (18 + (savingsRate / 20) * 12).round();
      } else {
        // Spending exceeds income
        final deficitRatio = (-savingsRate / 100.0).clamp(0.0, 1.0);
        cashflowPoints = (18 * (1.0 - deficitRatio)).round();
      }
    } else {
      // No income recorded this month yet: judge by balance runway vs monthly spend
      if (monthlySpending <= 0) {
        cashflowPoints = totalActiveBalance > 0 ? 28 : 18;
      } else {
        final runway = totalActiveBalance / monthlySpending;
        cashflowPoints = (runway.clamp(0.0, 3.0) / 3.0 * 32).round();
      }
    }
    cashflowPoints = cashflowPoints.clamp(0, 35);

    // 2. Budget & Spending Pace Pillar (0..25 pts)
    final bool hasBudgetLimit = totalMonthlyBudget > 0;
    final double monthProgress = daysElapsed / daysInMonth;
    int budgetPoints;
    if (hasBudgetLimit) {
      final usedRatio = monthlySpending / totalMonthlyBudget;
      if (usedRatio <= monthProgress * 0.95) {
        budgetPoints = 25;
      } else if (usedRatio <= 0.85) {
        budgetPoints = 21;
      } else if (usedRatio <= 1.0) {
        final over = ((usedRatio - 0.85) / 0.15).clamp(0.0, 1.0);
        budgetPoints = (20 - over * 8).round();
      } else {
        final excess = (usedRatio - 1.0).clamp(0.0, 1.0);
        budgetPoints = (11 * (1.0 - excess)).round();
      }
    } else {
      // No explicit card limits: compare projected spend vs available pool
      final poolRef =
          math.max(monthlyIncome, totalActiveBalance + monthlySpending);
      if (poolRef <= 0) {
        budgetPoints = 15;
      } else {
        final dailyAvg = monthlySpending / daysElapsed;
        final proj = dailyAvg * daysInMonth + unpaidBillsThisMonth;
        final ratio = proj / poolRef;
        if (ratio <= 0.65) {
          budgetPoints = 25;
        } else if (ratio <= 0.90) {
          budgetPoints = 20;
        } else if (ratio <= 1.05) {
          budgetPoints = 13;
        } else {
          budgetPoints = 6;
        }
      }
    }
    budgetPoints = budgetPoints.clamp(0, 25);

    // 3. Debt Load Pillar (0..20 pts)
    int debtPoints;
    if (totalPayableRemaining <= 0) {
      debtPoints = 20;
    } else {
      final liquidAssets = math.max(1.0, totalActiveBalance + totalSavingsSaved);
      final debtRatio = totalPayableRemaining / liquidAssets;
      if (debtRatio <= 0.15) {
        debtPoints = 18;
      } else if (debtRatio <= 0.40) {
        debtPoints = 14;
      } else if (debtRatio <= 0.80) {
        debtPoints = 9;
      } else {
        debtPoints = 4;
      }
    }
    debtPoints = debtPoints.clamp(0, 20);

    // 4. Reserve & Savings Cushion Pillar (0..20 pts)
    int reservePoints;
    final totalCushion =
        math.max(0.0, totalActiveBalance - unpaidBillsThisMonth) +
            math.max(0.0, totalSavingsSaved);
    if (totalCushion <= 0) {
      reservePoints = 2;
    } else if (monthlySpending <= 0) {
      reservePoints = totalSavingsSaved > 0 ? 20 : 16;
    } else {
      final monthsCovered = totalCushion / monthlySpending;
      if (monthsCovered >= 3.0) {
        reservePoints = 20;
      } else if (monthsCovered >= 1.5) {
        reservePoints = 16;
      } else if (monthsCovered >= 0.75) {
        reservePoints = 12;
      } else {
        reservePoints = (monthsCovered / 0.75 * 10).round().clamp(3, 10);
      }
    }
    reservePoints = reservePoints.clamp(0, 20);

    final totalScore =
        (cashflowPoints + budgetPoints + debtPoints + reservePoints)
            .clamp(0, 100);
    final grade = totalScore >= 80
        ? FinancialHealthGrade.excellent
        : totalScore >= 65
            ? FinancialHealthGrade.healthy
            : totalScore >= 45
                ? FinancialHealthGrade.caution
                : FinancialHealthGrade.critical;

    // Safe-to-Spend Daily Pool Calculation
    final liquidAfterBills =
        math.max(0.0, totalActiveBalance - unpaidBillsThisMonth);
    double safePool;
    if (hasBudgetLimit) {
      final budgetRemaining =
          math.max(0.0, totalMonthlyBudget - monthlySpending);
      safePool = math.min(budgetRemaining, liquidAfterBills);
    } else if (monthlyIncome > 0 && monthlyIncome > monthlySpending) {
      final incomeRemaining =
          math.max(0.0, monthlyIncome - monthlySpending - unpaidBillsThisMonth);
      safePool = math.min(incomeRemaining, liquidAfterBills);
    } else {
      safePool = liquidAfterBills;
    }

    final safeToSpendPerDay = safePool / daysRemaining;
    final dailyAverageSpend = monthlySpending / daysElapsed;
    final projectedMonthEndSpend =
        (dailyAverageSpend * daysInMonth) + unpaidBillsThisMonth;

    return FinancialHealthMetrics(
      score: totalScore,
      grade: grade,
      cashflowPoints: cashflowPoints,
      budgetPoints: budgetPoints,
      debtPoints: debtPoints,
      reservePoints: reservePoints,
      safeToSpendPerDay: safeToSpendPerDay,
      remainingSafePool: safePool,
      projectedMonthEndSpend: projectedMonthEndSpend,
      dailyAverageSpend: dailyAverageSpend,
      savingsRatePercent: savingsRate,
      daysElapsed: daysElapsed,
      daysRemaining: daysRemaining,
      daysInMonth: daysInMonth,
      unpaidBillsThisMonth: unpaidBillsThisMonth,
      hasBudgetLimit: hasBudgetLimit,
      isStarterState: false,
    );
  }
}
