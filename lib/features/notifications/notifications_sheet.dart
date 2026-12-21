import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../data/models/debt_record.dart';
import '../../data/models/transaction_record.dart';
import '../../services/cosmic_rank_service.dart';
import '../../services/daily_limit_service.dart';
import '../../state/astralith_providers.dart';
import '../debts/debts_screen.dart';
import '../goals/savings_goals_screen.dart';
import '../home/widgets/transaction_detail_sheet.dart';
import '../insights/widgets/daily_limit_sheet.dart';
import '../recurring/recurring_bills_screen.dart';
import '../update/app_update_sheet.dart';
import 'auto_track_sheet.dart';

/// Working Interactive Notification Center (v1.6.0):
/// - Budget limit alerts (tap -> opens Insights)
/// - Upcoming recurring bills (inline "Pay Now" button + "Manage" link)
/// - Recent transaction activity (tap -> opens TransactionDetailSheet)
/// - Mark all read & swipe-to-dismiss support
class NotificationsSheet extends ConsumerWidget {
  const NotificationsSheet({
    super.key,
    required this.onOpenInsights,
  });

  final VoidCallback onOpenInsights;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();

    final s = state.strings;
    final notifier = ref.read(astralithProvider.notifier);
    final now = DateTime.now();

    final visibleBudgetAlerts = state.budgetAlerts
        .where(
          (a) => !state.dismissedNotificationIds.contains('budget_${a.card.id}'),
        )
        .toList();

    final visibleBills = state.recurringBills
        .where(
          (b) =>
              b.isActive &&
              !b.isPaidForDate(now) &&
              !state.dismissedNotificationIds.contains('bill_${b.id}'),
        )
        .toList();

    final visibleTxs = state.transactions
        .take(3)
        .where(
          (tx) => !state.dismissedNotificationIds.contains('tx_${tx.id}'),
        )
        .toList();

    final updateState = ref.watch(appUpdateProvider);
    final updateRelease = updateState.lastResult?.release;
    final hasUpdate = updateState.hasUpdate && updateRelease != null;

    final visibleAnnouncements = ref
        .watch(announcementsProvider)
        .where((a) => !state.dismissedNotificationIds.contains('ann_${a.id}'))
        .toList();

    final isId = state.user.languageCode == 'id';
    final todayDate = DateTime(now.year, now.month, now.day);
    final dueDebts = state.debtRecords
        .where(
          (d) =>
              !d.isSettled &&
              d.dueDate != null &&
              !DateTime(d.dueDate!.year, d.dueDate!.month, d.dueDate!.day)
                  .isAfter(todayDate.add(const Duration(days: 2))) &&
              !state.dismissedNotificationIds.contains('debt_${d.id}'),
        )
        .toList();

    final nearGoals = state.savingsGoals
        .where(
          (g) =>
              g.progress >= 0.80 &&
              !state.dismissedNotificationIds.contains('goal_${g.id}'),
        )
        .toList();

    final hasLoggedToday = state.transactions.any(
      (tx) =>
          tx.createdAt.year == now.year &&
          tx.createdAt.month == now.month &&
          tx.createdAt.day == now.day,
    );
    final rankProgress = CosmicRankService.evaluate(state.transactions);
    final showStreakNudge = !hasLoggedToday &&
        !state.dismissedNotificationIds.contains(
          'streak_${now.year}_${now.month}_${now.day}',
        );

    final dailyCfg = ref.watch(dailyLimitProvider);
    final dailyStatus = DailyLimitStatus(
      isActive: dailyCfg.isActive,
      limitDisplay: dailyCfg.amountInCurrency(state.displayCurrency),
      spentToday: state.todaySpending,
    );
    final showDailyAlert = dailyStatus.isWarning || dailyStatus.isExceeded;
    final autoTrack = ref.watch(autoTrackProvider);
    final hasAutoTrackPending = autoTrack.pendingInbox.isNotEmpty;

    final hasAny = hasUpdate ||
        hasAutoTrackPending ||
        showDailyAlert ||
        visibleAnnouncements.isNotEmpty ||
        visibleBudgetAlerts.isNotEmpty ||
        visibleBills.isNotEmpty ||
        dueDebts.isNotEmpty ||
        nearGoals.isNotEmpty ||
        showStreakNudge ||
        visibleTxs.isNotEmpty;

    final p = AstralithPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
        border: Border(top: BorderSide(color: p.borderStrong)),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.82,
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: 16),

          // Header with unread badge + Mark all read action
          Row(
            children: [
              const AstralithIcon(
                AwesomeIcon.notificationBing,
                color: AstralithColors.solarYellowDeep,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        s.notifications,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (state.unreadNotificationCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AstralithColors.solarYellow,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${state.unreadNotificationCount}',
                          style: const TextStyle(
                            color: AstralithColors.obsidianBg,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (state.unreadNotificationCount > 0)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () {
                    AstralithHaptics.light();
                    notifier.markAllNotificationsRead();
                  },
                  child: Text(
                    s.markAllRead,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AstralithColors.mintEmerald,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          if (!hasAny)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Center(
                child: Column(
                  children: [
                    AstralithIcon(
                      AwesomeIcon.tickCircle,
                      size: 40,
                      color: AstralithColors.vibrantGreen.withOpacity(0.85),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.allCaughtUp,
                      style: const TextStyle(
                        color: AstralithColors.mutedDarkText,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 0. Pending Auto-Detected Transactions + App Update Alert
                    if (hasAutoTrackPending) ...[
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.medium();
                          final nav = Navigator.of(context);
                          nav.pop();
                          showModalBottomSheet<void>(
                            context: nav.context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const AutoTrackSheet(),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AstralithColors.skyCyan.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AstralithColors.skyCyan.withOpacity(0.45),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AstralithColors.skyCyan
                                      .withOpacity(0.20),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: const AstralithIcon(
                                  AwesomeIcon.notificationBing,
                                  size: 20,
                                  color: AstralithColors.skyCyan,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isId
                                          ? '${autoTrack.pendingInbox.length} Transaksi Auto-Catat Menunggu'
                                          : '${autoTrack.pendingInbox.length} Auto-Detected Transactions Ready',
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isId
                                          ? 'Ketuk untuk konfirmasi & simpan ke dompet'
                                          : 'Tap to review & save into your wallet',
                                      style: TextStyle(
                                        color: p.inkSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AstralithIcon(
                                AwesomeIcon.arrowRight,
                                size: 16,
                                color: p.inkSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (hasUpdate) ...[
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.medium();
                          final nav = Navigator.of(context);
                          nav.pop();
                          showModalBottomSheet<void>(
                            context: nav.context,
                            isScrollControlled: true,
                            isDismissible: !updateRelease.isMandatory,
                            enableDrag: !updateRelease.isMandatory,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const AppUpdateSheet(),
                          );
                        },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AstralithColors.vibrantGreen.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: AstralithColors.vibrantGreen.withOpacity(0.45),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AstralithColors.vibrantGreen
                                      .withOpacity(0.22),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.center,
                                child: const AstralithIcon(
                                  AwesomeIcon.sparkle,
                                  size: 20,
                                  color: AstralithColors.vibrantGreen,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${s.updateAvailable} · v${updateRelease.version}',
                                      style: TextStyle(
                                        color: p.ink,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.downloadAndInstall,
                                      style: TextStyle(
                                        color: p.positiveGreen,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AstralithIcon(
                                AwesomeIcon.arrowRight,
                                size: 18,
                                color: p.positiveGreen,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // 0.25 Live Daily Limit Warning / Exceeded Alert
                    if (showDailyAlert) ...[
                      _SectionLabel(
                        title: isId ? 'Batas Harian' : 'Daily Limit',
                      ),
                      _NotificationTile(
                        isUnread: true,
                        icon: AwesomeIcon.warning,
                        iconColor: dailyStatus.isExceeded
                            ? AstralithColors.errorRed
                            : AstralithColors.warningAmber,
                        title: dailyStatus.isExceeded
                            ? (isId
                                ? 'Batas harian terlewati (${(dailyStatus.ratio * 100).round()}%)'
                                : 'Daily limit exceeded (${(dailyStatus.ratio * 100).round()}%)')
                            : (isId
                                ? 'Mendekati batas harian (${(dailyStatus.ratio * 100).round()}%)'
                                : 'Approaching daily limit (${(dailyStatus.ratio * 100).round()}%)'),
                        subtitle:
                            '${CurrencyFormatter.formatInline(dailyStatus.spentToday, currency: state.displayCurrency, languageCode: state.user.languageCode)} / ${CurrencyFormatter.formatInline(dailyStatus.limitDisplay, currency: state.displayCurrency, languageCode: state.user.languageCode)}',
                        onTap: () {
                          AstralithHaptics.light();
                          final nav = Navigator.of(context);
                          nav.pop();
                          showModalBottomSheet<void>(
                            context: nav.context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const DailyLimitSheet(),
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                    ],

                    // 0.5 Developer Broadcast Announcements
                    if (visibleAnnouncements.isNotEmpty) ...[
                      _SectionLabel(title: s.developerAnnouncements),
                      ...visibleAnnouncements.map((ann) {
                        final id = 'ann_${ann.id}';
                        final isUnread = !state.readNotificationIds.contains(id);
                        final accent = switch (ann.severity) {
                          'warning' => AstralithColors.warningAmber,
                          'update' => AstralithColors.vibrantGreen,
                          _ => AstralithColors.skyCyan,
                        };
                        final icon = switch (ann.severity) {
                          'warning' => AwesomeIcon.warning,
                          'update' => AwesomeIcon.sparkle,
                          _ => AwesomeIcon.notificationBing,
                        };
                        final body = ann.bodyFor(state.user.languageCode);
                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(id),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: isUnread,
                            icon: icon,
                            iconColor: accent,
                            title: ann.titleFor(state.user.languageCode),
                            subtitle: body.isNotEmpty
                                ? body
                                : DateFormat('MMM d, HH:mm')
                                    .format(ann.createdAt),
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(id);
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                    ],

                    // 1. Budget Alerts
                    if (visibleBudgetAlerts.isNotEmpty) ...[
                      _SectionLabel(title: s.budgetAlerts),
                      ...visibleBudgetAlerts.map((alert) {
                        final id = 'budget_${alert.card.id}';
                        final isUnread = !state.readNotificationIds.contains(id);
                        final pct = (alert.ratio * 100).round();
                        final accent = alert.isExceeded
                            ? AstralithColors.errorRed
                            : AstralithColors.warningAmber;

                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(id),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: isUnread,
                            icon: AwesomeIcon.warning,
                            iconColor: accent,
                            title: alert.card.label,
                            subtitle:
                                '${alert.isExceeded ? s.budgetExceeded100 : s.budgetWarning80} · $pct%',
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(id);
                              Navigator.of(context).pop();
                              onOpenInsights();
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                    ],

                    // 1.5 Smart Personal Alerts (Cosmic Streak, Due Debts, Savings Milestones)
                    if (showStreakNudge ||
                        dueDebts.isNotEmpty ||
                        nearGoals.isNotEmpty) ...[
                      _SectionLabel(
                        title: isId ? 'PENGINGAT CERDAS' : 'SMART ALERTS',
                      ),
                      if (showStreakNudge) ...[
                        Dismissible(
                          key: ValueKey(
                            'streak_${now.year}_${now.month}_${now.day}',
                          ),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(
                            'streak_${now.year}_${now.month}_${now.day}',
                          ),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: !state.readNotificationIds.contains(
                              'streak_${now.year}_${now.month}_${now.day}',
                            ),
                            icon: AwesomeIcon.sparkle,
                            iconColor: AstralithColors.solarYellow,
                            title: isId
                                ? 'Jaga Streak ${rankProgress.currentStreakDays} Hari (${rankProgress.tier.title})'
                                : 'Keep Your ${rankProgress.currentStreakDays}-Day Streak (${rankProgress.tier.title})',
                            subtitle: isId
                                ? 'Belum ada transaksi hari ini. Catat 1 transaksi atau tanya Astra AI agar streak tetap menyala!'
                                : 'No transactions logged today yet. Record one now to protect your streak!',
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(
                                'streak_${now.year}_${now.month}_${now.day}',
                              );
                              Navigator.of(context).pop();
                            },
                          ),
                        ),
                      ],
                      ...dueDebts.map((debt) {
                        final id = 'debt_${debt.id}';
                        final isUnread = !state.readNotificationIds.contains(id);
                        final remDisp = CurrencyFormatter.convert(
                          amount: debt.remainingAmount,
                          fromCurrency: debt.currency,
                          toCurrency: state.displayCurrency,
                        );
                        final remStr = CurrencyFormatter.formatInline(
                          remDisp,
                          currency: state.displayCurrency,
                          languageCode: state.user.languageCode,
                        );
                        final isRec = debt.type == DebtType.receivable;
                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(id),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: isUnread,
                            icon: AwesomeIcon.people,
                            iconColor: debt.isOverdue
                                ? AstralithColors.novaCoral
                                : AstralithColors.warningAmber,
                            title: isRec
                                ? (isId
                                    ? 'Piutang: ${debt.personName}'
                                    : 'Receivable: ${debt.personName}')
                                : (isId
                                    ? 'Utang: ${debt.personName}'
                                    : 'Debt: ${debt.personName}'),
                            subtitle: isId
                                ? '${debt.isOverdue ? 'Lewat jatuh tempo' : 'Segera jatuh tempo'} · Sisa $remStr'
                                : '${debt.isOverdue ? 'Overdue' : 'Due soon'} · Remaining $remStr',
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(id);
                              Navigator.of(context).pop();
                              Navigator.of(context).push(
                                AstralithPageRoute(
                                  builder: (_) => const DebtsScreen(),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                      ...nearGoals.map((goal) {
                        final id = 'goal_${goal.id}';
                        final isUnread = !state.readNotificationIds.contains(id);
                        final pct = (goal.progress * 100).round().clamp(0, 100);
                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(id),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: isUnread,
                            icon: AwesomeIcon.tickCircle,
                            iconColor: AstralithColors.vibrantGreen,
                            title: isId
                                ? 'Target "${goal.title}" Sudah $pct%! 🎯'
                                : 'Goal "${goal.title}" Reached $pct%! 🎯',
                            subtitle: pct >= 100
                                ? (isId
                                    ? 'Selamat! Target tabunganmu telah tercapai sepenuhnya.'
                                    : 'Congrats! Your savings goal is 100% funded.')
                                : (isId
                                    ? 'Sedikit lagi tercapai — ketuk untuk melihat progres targetmu.'
                                    : 'Almost there — tap to view your savings goal progress.'),
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(id);
                              Navigator.of(context).pop();
                              Navigator.of(context).push(
                                AstralithPageRoute(
                                  builder: (_) => const SavingsGoalsScreen(),
                                ),
                              );
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                    ],

                    // 2. Upcoming Recurring Bills with inline working Pay Now button
                    if (visibleBills.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(child: _SectionLabel(title: s.upcomingBills)),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              AstralithHaptics.light();
                              Navigator.of(context).pop();
                              Navigator.of(context).push(
                                AstralithPageRoute(
                                  builder: (_) => const RecurringBillsScreen(),
                                ),
                              );
                            },
                            child: Text(
                              s.manageBills,
                              style: const TextStyle(
                                color: AstralithColors.solarYellow,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      ...visibleBills.map((bill) {
                        final id = 'bill_${bill.id}';
                        final isUnread = !state.readNotificationIds.contains(id);
                        final card = state.cardsById[bill.cardId];
                        final amt = CurrencyFormatter.convert(
                          amount: bill.amount,
                          fromCurrency: bill.currency,
                          toCurrency: state.displayCurrency,
                        );
                        final daysLeft = bill.daysUntilDue(now);

                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(id),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: isUnread,
                            icon: AwesomeIcon.repeat,
                            iconColor: card?.colorTheme.primary ??
                                AstralithColors.skyCyan,
                            title: bill.title,
                            subtitle:
                                '${s.dueInDays(daysLeft)} · ${CurrencyFormatter.formatInline(amt, currency: state.displayCurrency, languageCode: state.user.languageCode, compact: true)}',
                            trailing: Material(
                              color: AstralithColors.pureWhite,
                              borderRadius: BorderRadius.circular(14),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () async {
                                  AstralithHaptics.medium();
                                  final ok =
                                      await notifier.payRecurringBillNow(bill);
                                  notifier.markNotificationRead(id);
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? '${bill.title}: ${s.billPaidSuccess}'
                                            : s.insufficientBalance,
                                      ),
                                      backgroundColor: ok
                                          ? AstralithColors.vibrantGreen
                                          : AstralithColors.errorRed,
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    s.payNow,
                                    style: const TextStyle(
                                      color: AstralithColors.obsidianBg,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(id);
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 12),
                    ],

                    // 3. Recent Activity Alerts
                    if (visibleTxs.isNotEmpty) ...[
                      _SectionLabel(title: s.recentActivity),
                      ...visibleTxs.map((tx) {
                        final id = 'tx_${tx.id}';
                        final isUnread = !state.readNotificationIds.contains(id);
                        final isIncome = tx.type == TransactionType.income;
                        final amt = CurrencyFormatter.convert(
                          amount: tx.amount,
                          fromCurrency: tx.currency,
                          toCurrency: state.displayCurrency,
                        );
                        return Dismissible(
                          key: ValueKey(id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => notifier.dismissNotification(id),
                          background: _dismissBg(),
                          child: _NotificationTile(
                            isUnread: isUnread,
                            icon: isIncome
                                ? AwesomeIcon.receive
                                : AwesomeIcon.send,
                            iconColor: isIncome
                                ? AstralithColors.vibrantGreen
                                : AstralithColors.skyCyan,
                            title: tx.merchantName,
                            subtitle:
                                '${s.categoryLabel(tx.category)} · ${DateFormat('MMM d, HH:mm').format(tx.createdAt)}',
                            trailing: Text(
                              CurrencyFormatter.formatTransactionRow(
                                amt,
                                currency: state.displayCurrency,
                                isIncome: isIncome,
                                languageCode: state.user.languageCode,
                              ),
                              style: AstralithTheme.numericStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isIncome ? p.positiveGreen : p.ink,
                              ),
                            ),
                            onTap: () {
                              AstralithHaptics.light();
                              notifier.markNotificationRead(id);
                              Navigator.of(context).pop();
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) =>
                                    TransactionDetailSheet(transaction: tx),
                              );
                            },
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dismissBg() {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.only(right: 18),
      decoration: BoxDecoration(
        color: AstralithColors.errorRed.withOpacity(0.22),
        borderRadius: BorderRadius.circular(18),
      ),
      alignment: Alignment.centerRight,
      child: const AstralithIcon(
        AwesomeIcon.trash,
        size: 20,
        color: AstralithColors.errorRed,
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Text(
        title,
        style: TextStyle(
          color: p.inkSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.isUnread,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final bool isUnread;
  final AwesomeIcon icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: isUnread ? p.surfaceElevated : p.bg,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isUnread ? p.borderStrong : p.border,
              ),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: iconColor.withOpacity(0.16),
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: AstralithIcon(icon, color: iconColor, size: 19),
                    ),
                    if (isUnread)
                      Positioned(
                        right: -1,
                        top: -1,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: AstralithColors.solarYellowDeep,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: p.inkSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (trailing != null) ...[
                  const SizedBox(width: 10),
                  trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
