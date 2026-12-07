import 'package:intl/intl.dart';
import '../core/utils/currency_formatter.dart';
import '../data/models/debt_record.dart';
import '../data/models/investment_holding.dart';
import '../data/models/transaction_record.dart';
import '../features/insights/financial_health_calculator.dart';
import '../state/astralith_providers.dart';
import 'cosmic_rank_service.dart';
import 'market_ticker_service.dart';
import 'privacy_mode_service.dart';
import 'smart_quick_log_parser.dart';

class AstraAiReply {
  const AstraAiReply({
    required this.text,
    this.pendingLog,
    this.followUpPrompts = const [],
  });

  final String text;
  final ParsedQuickLog? pendingLog;
  final List<String> followUpPrompts;
}

/// Offline-first Personal Finance AI Engine powering "Astra AI" chat.
/// Analyzes the user's real wallets, transactions, bills, debts, portfolio,
/// Cosmic Rank, and live market prices privately on-device.
abstract final class AstraAiEngine {
  static AstraAiReply welcome({
    required String userName,
    required bool isId,
  }) {
    final first = userName.trim().split(' ').first;
    if (isId) {
      return AstraAiReply(
        text:
            'Halo $first! Saya **Astra AI**, asisten keuangan pribadimu.\n\n'
            'Kamu bisa langsung curhat atau perintah santai, misalnya:\n'
            '• *"Kopi kenangan 28rb pakai GoPay"* → langsung saya siapkan untuk dicatat\n'
            '• *"Ringkasan keuangan bulan ini"* atau *"Cek saldo semua dompet"*\n'
            '• *"Bisa beli sepatu 600rb gak?"* → saya hitung aman tidaknya\n'
            '• *"Harga emas & BTC sekarang"* atau *"Cek rank & streak saya"*',
        followUpPrompts: const [
          'Ringkasan bulan ini',
          'Cek saldo semua dompet',
          'Kopi 28rb pakai GoPay',
          'Harga emas & BTC sekarang',
        ],
      );
    }
    return AstraAiReply(
      text:
          'Hi $first! I\'m **Astra AI**, your personal finance assistant.\n\n'
          'Try asking or logging naturally:\n'
          '• *"Coffee 12 via GoPay"* → instant parsed transaction card\n'
          '• *"Monthly summary"* or *"Check all wallet balances"*\n'
          '• *"Can I afford 500?"* → smart affordability check\n'
          '• *"Gold & BTC live prices"* or *"My cosmic rank & streak"*',
      followUpPrompts: const [
        'Monthly summary',
        'Check all wallet balances',
        'Coffee 12 via GoPay',
        'Gold & BTC prices',
      ],
    );
  }

  static AstraAiReply respond({
    required String userMessage,
    required AstralithState state,
    required List<InvestmentHolding> holdings,
    required MarketSnapshot? marketSnapshot,
    bool privacyMode = false,
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final isId = state.user.languageCode == 'id';
    final displayCurrency = state.displayCurrency;
    final raw = userMessage.trim();
    final lower = raw.toLowerCase();

    String fmt(double amount, {bool compact = false}) {
      if (privacyMode) return PrivacyModeService.maskedAmount(displayCurrency);
      return CurrencyFormatter.formatInline(
        amount,
        currency: displayCurrency,
        languageCode: state.user.languageCode,
        compact: compact,
      );
    }

    // Precompute month stats & health score
    final monthTxs = state.transactions.where((tx) {
      return tx.createdAt.year == refNow.year &&
          tx.createdAt.month == refNow.month;
    }).toList();

    double monthIncome = 0;
    double monthSpend = 0;
    final Map<String, double> spendByCategory = {};
    TransactionRecord? biggestExpense;
    double biggestExpenseDisplay = 0;

    for (final tx in monthTxs) {
      final amt = CurrencyFormatter.convert(
        amount: tx.amount,
        fromCurrency: tx.currency,
        toCurrency: displayCurrency,
      );
      if (tx.type == TransactionType.income) {
        monthIncome += amt;
      } else if (tx.type == TransactionType.expense) {
        monthSpend += amt;
        spendByCategory[tx.category] =
            (spendByCategory[tx.category] ?? 0) + amt;
        if (amt > biggestExpenseDisplay) {
          biggestExpenseDisplay = amt;
          biggestExpense = tx;
        }
      }
    }

    double totalBudget = 0;
    for (final c in state.cards) {
      if (c.isActive && c.monthlyLimit != null && c.monthlyLimit! > 0) {
        totalBudget += CurrencyFormatter.convert(
          amount: c.monthlyLimit!,
          fromCurrency: c.currency,
          toCurrency: displayCurrency,
        );
      }
    }

    double unpaidBills = 0;
    final unpaidBillItems = state.recurringBills
        .where((b) => b.isActive && !b.isPaidForDate(refNow))
        .toList();
    for (final b in unpaidBillItems) {
      unpaidBills += CurrencyFormatter.convert(
        amount: b.amount,
        fromCurrency: b.currency,
        toCurrency: displayCurrency,
      );
    }

    double openPayables = 0;
    double openReceivables = 0;
    for (final d in state.debtRecords) {
      if (d.isSettled) continue;
      final rem = CurrencyFormatter.convert(
        amount: d.remainingAmount,
        fromCurrency: d.currency,
        toCurrency: displayCurrency,
      );
      if (d.type == DebtType.payable) {
        openPayables += rem;
      } else {
        openReceivables += rem;
      }
    }

    final health = FinancialHealthCalculator.compute(
      monthlyIncome: monthIncome,
      monthlySpending: monthSpend,
      totalActiveBalance: state.totalActiveBalance,
      totalMonthlyBudget: totalBudget,
      totalPayableRemaining: openPayables,
      totalSavingsSaved: state.totalSavingsSavedDisplay,
      unpaidBillsThisMonth: unpaidBills,
      now: refNow,
    );

    double portfolioIdr = 0;
    double portfolioCostIdr = 0;
    for (final h in holdings) {
      portfolioIdr += h.currentValueIdr(marketSnapshot);
      portfolioCostIdr += h.costBasisIdr();
    }
    final portfolioDisplay = CurrencyFormatter.convert(
      amount: portfolioIdr,
      fromCurrency: 'IDR',
      toCurrency: displayCurrency,
    );
    final netWorth = state.totalActiveBalance +
        state.totalSavingsSavedDisplay +
        portfolioDisplay -
        openPayables;

    // 1. Affordability / Savings Goal Simulation ("bisa beli 500rb?", "aman beli?", "nabung 10jt")
    final isAffordQuery = _hasAny(lower, [
      'bisa beli',
      'aman beli',
      'cukup beli',
      'mampu beli',
      'afford',
      'can i buy',
      'simulasi nabung',
      'target nabung',
      'nabung',
      'save for',
    ]);
    if (isAffordQuery) {
      final parsed = SmartQuickLogParser.parse(raw, cards: state.cards);
      if (parsed.amount > 0) {
        final target = parsed.amount;
        final safePool = health.remainingSafePool;
        final balance = state.totalActiveBalance;
        final monthlyNet = (monthIncome - monthSpend);

        if (lower.contains('nabung') || lower.contains('save for')) {
          final dailySave = health.safeToSpendPerDay > 0
              ? (health.safeToSpendPerDay * 0.4)
              : (balance > 0 ? balance * 0.03 : 50000.0);
          final estDays =
              dailySave > 0 ? (target / dailySave).ceil().clamp(1, 3650) : 30;
          final estMonths = monthlyNet > 0
              ? (target / monthlyNet).ceil().clamp(1, 120)
              : null;
          return AstraAiReply(
            text: isId
                ? '🎯 **Simulasi Target ${fmt(target)}**\n\n'
                    '• Saldo aktif saat ini: **${fmt(balance)}**\n'
                    '• Jika menyisihkan **${fmt(dailySave)}/hari**, target tercapai sekitar **$estDays hari**.\n'
                    '${estMonths != null ? '• Dengan surplus bulan ini (**${fmt(monthlyNet)}/bln**), estimasi tercapai dalam **~$estMonths bulan**.\n' : ''}'
                    '\nTip: Kamu juga bisa buat Target Tabungan resmi di tab **Analitik → Target Tabungan**!'
                : '🎯 **Savings Simulation for ${fmt(target)}**\n\n'
                    '• Current active balance: **${fmt(balance)}**\n'
                    '• Saving **${fmt(dailySave)}/day** reaches this in about **$estDays days**.\n'
                    '${estMonths != null ? '• At your current monthly surplus (**${fmt(monthlyNet)}/mo**), estimate is **~$estMonths months**.' : ''}',
            followUpPrompts: isId
                ? const ['Ringkasan bulan ini', 'Tips hemat keuangan']
                : const ['Monthly summary', 'Saving tips'],
          );
        }

        // Affordability verdict
        final String verdict;
        if (target <= safePool * 0.45 && target <= balance * 0.35) {
          verdict = isId
              ? '✅ **Aman banget dibeli sekarang!** Pembelian ini masih jauh di bawah batas aman sisa bulanmu.'
              : '✅ **Safe to buy right now!** Well within your remaining monthly safe budget.';
        } else if (target <= balance && target <= safePool) {
          verdict = isId
              ? '⚠️ **Bisa dibeli, tapi agak ketat.** Sisa anggaran aman bulan ini akan berkurang cukup besar.'
              : '⚠️ **Affordable, but tight.** It uses a big portion of your remaining safe budget.';
        } else {
          verdict = isId
              ? '🛑 **Sebaiknya ditunda / ditabung dulu.** Nominal ini melebihi batas aman sisa bulanmu (${fmt(safePool)}).'
              : '🛑 **Better to wait & save first.** This exceeds your remaining safe pool (${fmt(safePool)}).';
        }
        final afterBalance = balance - target;
        return AstraAiReply(
          text: isId
              ? '$verdict\n\n'
                  '• Harga rencana: **${fmt(target)}**\n'
                  '• Saldo aktif saat ini: **${fmt(balance)}**\n'
                  '• Sisa saldo jika dibeli: **${fmt(afterBalance)}**\n'
                  '• Batas aman harian saat ini: **${fmt(health.safeToSpendPerDay)}/hari**'
              : '$verdict\n\n'
                  '• Planned cost: **${fmt(target)}**\n'
                  '• Active balance: **${fmt(balance)}**\n'
                  '• Balance after purchase: **${fmt(afterBalance)}**\n'
                  '• Current daily safe limit: **${fmt(health.safeToSpendPerDay)}/day**',
          followUpPrompts: isId
              ? const ['Tips hemat keuangan', 'Pengeluaran terbesar bulan ini']
              : const ['Saving tips', 'Biggest spending this month'],
        );
      }
    }

    // 2. Live Market Prices & Portfolio Check
    if (_hasAny(lower, [
      'emas',
      'gold',
      'perak',
      'silver',
      'btc',
      'bitcoin',
      'eth',
      'ethereum',
      'sol',
      'kripto',
      'crypto',
      'saham',
      'ihsg',
      'bbca',
      'bbri',
      'bmri',
      'tlkm',
      'nvda',
      'aapl',
      'tsla',
      'pasar',
      'market',
      'portofolio',
      'portfolio',
      'investasi',
    ])) {
      final buf = StringBuffer();
      if (holdings.isNotEmpty) {
        final pnlIdr = portfolioIdr - portfolioCostIdr;
        final pnlPct =
            portfolioCostIdr > 0 ? (pnlIdr / portfolioCostIdr) * 100.0 : 0.0;
        buf.writeln(
          isId
              ? '📈 **Portofolio Investasimu**\n• Nilai Live: **${fmt(portfolioDisplay)}** (${pnlIdr >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%)\n• Jumlah aset: **${holdings.length} aset**\n'
              : '📈 **Your Investment Portfolio**\n• Live Value: **${fmt(portfolioDisplay)}** (${pnlIdr >= 0 ? '+' : ''}${pnlPct.toStringAsFixed(1)}%)\n• Assets: **${holdings.length}**\n',
        );
      }
      if (marketSnapshot != null && marketSnapshot.quotes.isNotEmpty) {
        final quotes = marketSnapshot.quotes;
        final matched = quotes
            .where((q) => lower.contains(q.symbol.toLowerCase()))
            .toList();
        final pick = matched.isNotEmpty
            ? matched
            : quotes
                .where(
                  (q) => const ['EMAS', 'BTC', 'ETH', 'IHSG', 'BBCA', 'NVDA']
                      .contains(q.symbol),
                )
                .toList();
        buf.writeln(
          isId
              ? '🌐 **Harga Pasar Real-Time** (${DateFormat('HH:mm').format(marketSnapshot.updatedAt)}):'
              : '🌐 **Live Market Prices** (${DateFormat('HH:mm').format(marketSnapshot.updatedAt)}):',
        );
        for (final q in pick.take(6)) {
          final sign = q.isPositive ? '+' : '';
          String pStr;
          if (q.symbol == 'EMAS' || q.symbol == 'PERAK') {
            final perGram = MarketTickerService.goldIdrPerGram(
              q.price,
              marketSnapshot.usdIdrRate,
            );
            pStr = displayCurrency == 'IDR'
                ? 'Rp ${NumberFormat('#,##0', 'id_ID').format(perGram.round())}/g'
                : '\$${q.price.toStringAsFixed(0)}/oz';
          } else if (q.currency == 'IDR') {
            pStr =
                'Rp ${NumberFormat('#,##0', 'id_ID').format(q.price.round())}';
          } else if (q.currency == 'PTS') {
            pStr = NumberFormat('#,##0', 'id_ID').format(q.price.round());
          } else {
            pStr = q.price >= 1000
                ? '\$${NumberFormat('#,##0', 'en_US').format(q.price.round())}'
                : '\$${q.price.toStringAsFixed(2)}';
          }
          buf.writeln(
            '• **${q.symbol}**: $pStr ($sign${q.changePercent.toStringAsFixed(1)}%)',
          );
        }
      } else {
        buf.writeln(
          isId
              ? 'Harga pasar sedang disinkronkan. Coba lagi beberapa detik ya!'
              : 'Live market prices are syncing. Try again in a moment!',
        );
      }
      return AstraAiReply(
        text: buf.toString().trim(),
        followUpPrompts: isId
            ? const ['Cek saldo semua dompet', 'Ringkasan bulan ini']
            : const ['Check all wallet balances', 'Monthly summary'],
      );
    }

    // 3. Cosmic Rank, Streak & Missions
    if (_hasAny(lower, [
      'rank',
      'streak',
      'level',
      'misi',
      'mission',
      'shield',
      'stardust',
      'nebula',
      'celestia',
      'nova',
      'supernova',
      'astralis',
      'singularity',
    ])) {
      final rank = CosmicRankService.evaluate(state.transactions, now: refNow);
      final doneMissions =
          rank.weeklyMissions.where((m) => m.completed).length;
      final nextText = rank.nextTier != null
          ? (isId
              ? 'Target berikutnya: **${rank.nextTier!.title}** (${rank.nextTier!.requiredStreak} hari streak atau ${rank.nextTier!.requiredTransactions} transaksi).'
              : 'Next tier: **${rank.nextTier!.title}** (${rank.nextTier!.requiredStreak}d streak or ${rank.nextTier!.requiredTransactions} logs).')
          : (isId
              ? 'Kamu sudah mencapai puncak tertinggi **SINGULARITY**! 🌌'
              : 'You reached the legendary peak **SINGULARITY**! 🌌');
      return AstraAiReply(
        text: isId
            ? '✨ **Status Cosmic Rank Kamu**\n\n'
                '• Rank Saat Ini: **${rank.tier.title}** (${(rank.progressToNext * 100).round()}%)\n'
                '• Streak Aktif: **${rank.currentStreakDays} hari** (Terpanjang: ${rank.longestStreakDays} hari)\n'
                '• Total Tercatat: **${rank.totalTransactions} transaksi**\n'
                '• Streak Shield: **${rank.shieldRemainingThisMonth > 0 ? 'Siap (1×/bulan)' : 'Sedang melindungi bulan ini'}**\n'
                '• Misi Mingguan: **$doneMissions/${rank.weeklyMissions.length} selesai**\n\n'
                '$nextText'
            : '✨ **Your Cosmic Rank Status**\n\n'
                '• Current Tier: **${rank.tier.title}** (${(rank.progressToNext * 100).round()}%)\n'
                '• Active Streak: **${rank.currentStreakDays} days** (Best: ${rank.longestStreakDays} days)\n'
                '• Total Logged: **${rank.totalTransactions} transactions**\n'
                '• Streak Shield: **${rank.shieldRemainingThisMonth > 0 ? 'Ready (1×/mo)' : 'Active this month'}**\n'
                '• Weekly Missions: **$doneMissions/${rank.weeklyMissions.length} done**\n\n'
                '$nextText',
        followUpPrompts: isId
            ? const ['Ringkasan bulan ini', 'Kopi 25rb pakai GoPay']
            : const ['Monthly summary', 'Coffee 10 via GoPay'],
      );
    }

    // 4. Bills & Debts Check
    if (_hasAny(lower, [
      'tagihan',
      'rutin',
      'hutang',
      'utang',
      'piutang',
      'cicilan',
      'bill',
      'debt',
      'loan',
      'owed',
    ])) {
      final buf = StringBuffer();
      buf.writeln(
        isId ? '📋 **Status Tagihan & Hutang/Piutang**\n' : '📋 **Bills & Debts Overview**\n',
      );
      if (unpaidBillItems.isEmpty) {
        buf.writeln(
          isId
              ? '• Tagihan rutin bulan ini: ✅ Semua aman / belum ada yang jatuh tempo.'
              : '• Monthly recurring bills: ✅ All clear this month.',
        );
      } else {
        buf.writeln(
          isId
              ? '• Tagihan belum dibayar bulan ini (${unpaidBillItems.length}): **${fmt(unpaidBills)}**'
              : '• Unpaid bills this month (${unpaidBillItems.length}): **${fmt(unpaidBills)}**',
        );
        for (final b in unpaidBillItems.take(4)) {
          final bAmt = CurrencyFormatter.convert(
            amount: b.amount,
            fromCurrency: b.currency,
            toCurrency: displayCurrency,
          );
          buf.writeln(
            '  - ${b.title}: ${fmt(bAmt)} (${isId ? 'tgl' : 'day'} ${b.dueDayOfMonth})',
          );
        }
      }
      buf.writeln('');
      buf.writeln(
        isId
            ? '• Hutang aktif (harus dibayar): **${fmt(openPayables)}**\n'
                '• Piutang aktif (orang hutang ke kamu): **${fmt(openReceivables)}**'
            : '• Open Payables (you owe): **${fmt(openPayables)}**\n'
                '• Open Receivables (owed to you): **${fmt(openReceivables)}**',
      );
      return AstraAiReply(
        text: buf.toString().trim(),
        followUpPrompts: isId
            ? const ['Ringkasan bulan ini', 'Cek saldo semua dompet']
            : const ['Monthly summary', 'Check all wallet balances'],
      );
    }

    // 5. Wallet Balances & Total Net Worth
    if (_hasAny(lower, [
      'saldo',
      'dompet',
      'kartu',
      'wallet',
      'balance',
      'net worth',
      'kekayaan',
      'uang saya',
      'duit saya',
    ])) {
      final buf = StringBuffer();
      buf.writeln(
        isId
            ? '💳 **Saldo Dompet & Kekayaan Bersih**\n'
            : '💳 **Wallet Balances & Net Worth**\n',
      );
      for (final c in state.cards) {
        final bal = CurrencyFormatter.convert(
          amount: c.balance,
          fromCurrency: c.currency,
          toCurrency: displayCurrency,
        );
        final status = c.isFrozen
            ? (isId ? ' (Beku)' : ' (Frozen)')
            : (!c.isActive ? (isId ? ' (Nonaktif)' : ' (Inactive)') : '');
        buf.writeln('• **${c.label}**$status: ${fmt(bal)}');
      }
      buf.writeln('');
      buf.writeln(
        isId
            ? '💰 Total Saldo Aktif: **${fmt(state.totalActiveBalance)}**\n'
                '🏦 Target Tabungan: **${fmt(state.totalSavingsSavedDisplay)}**\n'
                '📈 Portofolio Investasi: **${fmt(portfolioDisplay)}**\n'
                '🌟 **Total Kekayaan Bersih: ${fmt(netWorth)}**'
            : '💰 Active Balance: **${fmt(state.totalActiveBalance)}**\n'
                '🏦 Savings Goals: **${fmt(state.totalSavingsSavedDisplay)}**\n'
                '📈 Investments: **${fmt(portfolioDisplay)}**\n'
                '🌟 **Total Net Worth: ${fmt(netWorth)}**',
      );
      return AstraAiReply(
        text: buf.toString().trim(),
        followUpPrompts: isId
            ? const ['Ringkasan bulan ini', 'Status tagihan & hutang']
            : const ['Monthly summary', 'Bills & debts status'],
      );
    }

    // 6. Top Spending & Personalized Saving Tips
    if (_hasAny(lower, [
      'terbesar',
      'boros',
      'hemat',
      'tips',
      'saran',
      'advice',
      'biggest',
      'top spend',
      'saving',
      'kurangi',
    ])) {
      final sortedCats = spendByCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (sortedCats.isEmpty) {
        return AstraAiReply(
          text: isId
              ? 'Belum ada pengeluaran tercatat bulan ini! Ketik transaksi pertamamu di sini, misalnya *"Makan siang 35rb pakai DANA"*.'
              : 'No expenses logged this month yet! Try logging your first one here, e.g. *"Lunch 15 via DANA"*.',
          followUpPrompts: isId
              ? const ['Makan siang 35rb pakai DANA', 'Cek saldo semua dompet']
              : const ['Lunch 15 via DANA', 'Check all wallet balances'],
        );
      }
      final topCat = sortedCats.first;
      final topPct = monthSpend > 0 ? ((topCat.value / monthSpend) * 100).round() : 0;
      final cut20 = topCat.value * 0.20;
      final catLabel = state.strings.categoryLabel(topCat.key);
      final bigLine = biggestExpense != null
          ? (isId
              ? '• Transaksi terbesar: **${biggestExpense.merchantName}** (${fmt(biggestExpenseDisplay)})'
              : '• Biggest single expense: **${biggestExpense.merchantName}** (${fmt(biggestExpenseDisplay)})')
          : '';

      return AstraAiReply(
        text: isId
            ? '🔍 **Analisis Pengeluaran & Tips Hemat**\n\n'
                '• Kategori paling besar bulan ini: **$catLabel** — **${fmt(topCat.value)}** ($topPct% dari total)\n'
                '$bigLine\n'
                '• Rata-rata harianmu: **${fmt(health.dailyAverageSpend)}/hari**\n\n'
                '💡 **Saran Astra AI:** Jika kamu pangkas pengeluaran **$catLabel** sebesar 20% saja, kamu langsung hemat **${fmt(cut20)}/bulan**! Jaga batas harian di sekitar **${fmt(health.safeToSpendPerDay)}/hari**.'
            : '🔍 **Spending Insights & Saving Tips**\n\n'
                '• Top category this month: **$catLabel** — **${fmt(topCat.value)}** ($topPct% of total)\n'
                '$bigLine\n'
                '• Daily average spend: **${fmt(health.dailyAverageSpend)}/day**\n\n'
                '💡 **Astra AI Tip:** Trimming **$catLabel** by just 20% saves you **${fmt(cut20)}/month**! Keep daily spending near **${fmt(health.safeToSpendPerDay)}/day**.',
        followUpPrompts: isId
            ? const ['Ringkasan bulan ini', 'Bisa beli barang 500rb gak?']
            : const ['Monthly summary', 'Can I afford 500?'],
      );
    }

    // 7. Monthly Summary / Financial Health Score
    if (_hasAny(lower, [
      'ringkasan',
      'laporan',
      'bulan ini',
      'skor',
      'kesehatan',
      'batas aman',
      'summary',
      'report',
      'health',
      'overview',
      'kondisi',
    ])) {
      final netMonth = monthIncome - monthSpend;
      final sortedCats = spendByCategory.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topCatsText = sortedCats.isEmpty
          ? (isId ? 'Belum ada pengeluaran.' : 'No expenses yet.')
          : sortedCats
              .take(3)
              .map(
                (e) =>
                    '• ${state.strings.categoryLabel(e.key)}: **${fmt(e.value)}**',
              )
              .join('\n');

      return AstraAiReply(
        text: isId
            ? '📊 **Ringkasan Keuangan Bulan Ini**\n\n'
                '• Pemasukan: **${fmt(monthIncome)}**\n'
                '• Pengeluaran: **${fmt(monthSpend)}**\n'
                '• Arus Kas Bersih: **${netMonth >= 0 ? '+' : '-'}${fmt(netMonth.abs())}**\n'
                '• Skor Kesehatan: **${health.score}/100 (${health.gradeLabel(isId: true)})**\n'
                '• Batas Aman Harian: **${fmt(health.safeToSpendPerDay)}/hari** (${health.daysRemaining} hari tersisa)\n\n'
                '**Top Kategori Pengeluaran:**\n$topCatsText'
            : '📊 **This Month\'s Financial Summary**\n\n'
                '• Income: **${fmt(monthIncome)}**\n'
                '• Spending: **${fmt(monthSpend)}**\n'
                '• Net Cashflow: **${netMonth >= 0 ? '+' : '-'}${fmt(netMonth.abs())}**\n'
                '• Health Score: **${health.score}/100 (${health.gradeLabel(isId: false)})**\n'
                '• Safe Daily Spend: **${fmt(health.safeToSpendPerDay)}/day** (${health.daysRemaining} days left)\n\n'
                '**Top Spending Categories:**\n$topCatsText',
        followUpPrompts: isId
            ? const [
                'Tips hemat keuangan',
                'Status tagihan & hutang',
                'Cek rank & streak saya',
              ]
            : const [
                'Saving tips',
                'Bills & debts status',
                'My cosmic rank & streak',
              ],
      );
    }

    // 8. Natural Transaction Logging Intent ("Kopi 28rb pakai GoPay", "Gaji 6jt masuk BCA")
    final parsedLog = SmartQuickLogParser.parse(raw, cards: state.cards);
    if (parsedLog.isValid && parsedLog.matchedCard != null) {
      final isInc = parsedLog.type == TransactionType.income;
      return AstraAiReply(
        text: isId
            ? 'Siap! Saya sudah membaca catatan ${isInc ? 'pemasukan' : 'pengeluaran'} ini. Cek detail di bawah lalu ketuk **Simpan Transaksi** ya 👇'
            : 'Got it! I parsed this ${isInc ? 'income' : 'expense'}. Review the card below and tap **Save Transaction** 👇',
        pendingLog: parsedLog,
        followUpPrompts: isId
            ? const ['Ringkasan bulan ini', 'Cek saldo semua dompet']
            : const ['Monthly summary', 'Check all wallet balances'],
      );
    }

    // 9. Greeting / General Help
    if (_hasAny(lower, [
      'halo',
      'hai',
      'hello',
      'hi',
      'pagi',
      'siang',
      'sore',
      'malam',
      'siapa kamu',
      'help',
      'bantuan',
      'fitur',
      'bisa apa',
    ])) {
      return welcome(userName: state.user.name, isId: isId);
    }

    // 10. Helpful Smart Fallback
    return AstraAiReply(
      text: isId
          ? 'Saya **Astra AI** siap bantu keuanganmu! Saat ini skor kesehatanmu **${health.score}/100** dengan batas aman **${fmt(health.safeToSpendPerDay)}/hari**.\n\n'
              'Coba ketik transaksi langsung seperti *"Makan siang 35rb pakai GoPay"*, atau pilih pertanyaan cepat di bawah ini:'
          : 'I\'m **Astra AI**, ready to help! Your current health score is **${health.score}/100** with a safe daily pace of **${fmt(health.safeToSpendPerDay)}/day**.\n\n'
              'Try typing a transaction like *"Lunch 15 via GoPay"*, or tap a quick prompt below:',
      followUpPrompts: isId
          ? const [
              'Ringkasan bulan ini',
              'Cek saldo semua dompet',
              'Tips hemat keuangan',
              'Harga emas & BTC sekarang',
            ]
          : const [
              'Monthly summary',
              'Check all wallet balances',
              'Saving tips',
              'Gold & BTC prices',
            ],
    );
  }

  static bool _hasAny(String text, List<String> keywords) =>
      keywords.any((k) => text.contains(k));
}
