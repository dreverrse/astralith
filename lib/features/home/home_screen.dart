import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../services/cloud_sync_service.dart';
import '../../state/astralith_providers.dart';
import '../recipients/recipients_screen.dart';
import '../recurring/recurring_bills_screen.dart';
import '../security/pin_lock_screen.dart';
import '../sync/cloud_sync_sheet.dart';
import '../transfer/send_request_sheet.dart';
import 'widgets/peeking_card_stack.dart';
import 'widgets/spending_summary_widget.dart';
import 'widgets/transaction_detail_sheet.dart';
import 'widgets/transactions_bottom_sheet.dart';

/// Home / Dashboard Screen (PRD Section 5.1)
class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateToCards,
    required this.onNavigateToInsights,
  });

  final VoidCallback onNavigateToCards;
  final VoidCallback onNavigateToInsights;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Center(
        child: CircularProgressIndicator(color: AstralithColors.solarYellow),
      );
    }

    final s = state.strings;
    final hasAlerts =
        state.budgetAlerts.isNotEmpty || state.recurringBills.isNotEmpty;

    final primaryCardColor = state.cards.isNotEmpty
        ? state.cards
            .firstWhere((c) => c.isActive, orElse: () => state.cards.first)
            .colorTheme
            .primary
        : AstralithColors.solarYellow;

    return Stack(
      children: [
        Positioned.fill(
          child: AmbientAuroraBackdrop(
            primaryGlow: primaryCardColor,
            secondaryGlow: AstralithColors.mintEmerald,
            intensity: 0.13,
          ),
        ),
        SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Bar: Profile Avatar (left) + Notification Bell (right)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          AstralithHaptics.light();
                          _showProfileSettingsSheet(context, ref);
                        },
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  colors: [
                                    AstralithColors.solarYellow,
                                    AstralithColors.mintEmerald,
                                  ],
                                ),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.18),
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _initials(state.user.name),
                                style: const TextStyle(
                                  color: AstralithColors.obsidianBg,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          state.user.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AstralithColors.pureWhite,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (state.user.isGoogleUser) ...[
                                        const SizedBox(width: 5),
                                        const Icon(
                                          Icons.verified_rounded,
                                          color: AstralithColors.skyCyan,
                                          size: 14,
                                        ),
                                      ],
                                    ],
                                  ),
                                  Text(
                                    state.user.email ?? state.user.handle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        AstralithHaptics.light();
                        _showNotificationsSheet(context, state);
                      },
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AstralithColors.glassFill,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AstralithColors.glassBorder,
                              ),
                            ),
                            child: const Icon(
                              Icons.notifications_none_rounded,
                              color: AstralithColors.pureWhite,
                              size: 22,
                            ),
                          ),
                          if (hasAlerts)
                            Positioned(
                              right: 2,
                              top: 2,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: state.budgetAlerts
                                          .any((a) => a.isExceeded)
                                      ? AstralithColors.errorRed
                                      : AstralithColors.solarYellow,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AstralithColors.obsidianBg,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

                // 2. Balance Hero Section + Peeking Card Stack on right edge
                SizedBox(
                  height: 162,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 20, right: 86, top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.totalBalance,
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 6),
                            AstralithMoneyText(
                              amount: state.totalActiveBalance,
                              currency: state.displayCurrency,
                              fontSize: 38,
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                // "Send" white pill + arrow icon
                                _QuickActionPill(
                                  label: s.send,
                                  icon: Icons.arrow_upward_rounded,
                                  isPrimary: true,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    Navigator.of(context).push(
                                      AstralithPageRoute(
                                        builder: (_) => const RecipientsScreen(
                                          initialMode: TransferMode.send,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                // "Request" translucent gray pill
                                _QuickActionPill(
                                  label: s.request,
                                  icon: Icons.arrow_downward_rounded,
                                  isPrimary: false,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    Navigator.of(context).push(
                                      AstralithPageRoute(
                                        builder: (_) => const RecipientsScreen(
                                          initialMode: TransferMode.request,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: PeekingCardStack(
                          cards: state.cards,
                          onOpenCards: () {
                            AstralithHaptics.light();
                            onNavigateToCards();
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 10),

                // 3. Spending Summary Widget (Dark glassmorphic card)
                SpendingSummaryWidget(
                  label: s.spending,
                  monthlySpending: state.currentMonthSpending,
                  currency: state.displayCurrency,
                  topMerchants: state.topSpendingItems,
                  onTap: () {
                    AstralithHaptics.light();
                    onNavigateToInsights();
                  },
                ),
              ],
            ),
          ),

          // 4. Transactions Draggable Pure-White Bottom Sheet
          TransactionsBottomSheet(
            transactions: state.transactions,
            cardsById: state.cardsById,
            displayCurrency: state.displayCurrency,
            strings: s,
            onTapTransaction: (tx) {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => TransactionDetailSheet(transaction: tx),
              );
            },
          ),
      ],
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  void _showNotificationsSheet(BuildContext context, AstralithState state) {
    final s = state.strings;
    showModalBottomSheet(
      context: context,
      backgroundColor: AstralithColors.charcoalBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                s.notifications,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                s.budgetAlerts,
                style: const TextStyle(
                  color: AstralithColors.mutedDarkText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              if (state.budgetAlerts.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AstralithColors.glassFill,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: AstralithColors.vibrantGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        s.noAlerts,
                        style: const TextStyle(color: AstralithColors.pureWhite),
                      ),
                    ],
                  ),
                )
              else
                ...state.budgetAlerts.map((alert) {
                  final pct = (alert.ratio * 100).round();
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: (alert.isExceeded
                              ? AstralithColors.errorRed
                              : AstralithColors.warningAmber)
                          .withOpacity(0.14),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: (alert.isExceeded
                                ? AstralithColors.errorRed
                                : AstralithColors.warningAmber)
                            .withOpacity(0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          color: alert.isExceeded
                              ? AstralithColors.errorRed
                              : AstralithColors.warningAmber,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${alert.card.label} (•••• ${alert.card.lastFour})',
                                style: const TextStyle(
                                  color: AstralithColors.pureWhite,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${alert.isExceeded ? s.budgetExceeded100 : s.budgetWarning80} · $pct%',
                                style: const TextStyle(
                                  color: AstralithColors.mutedDarkText,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    s.upcomingBills,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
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
              const SizedBox(height: 8),
              ...state.recurringBills.map((bill) {
                final card = state.cardsById[bill.cardId];
                final amount = CurrencyFormatter.convert(
                  amount: bill.amount,
                  fromCurrency: bill.currency,
                  toCurrency: state.displayCurrency,
                );
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AstralithColors.glassFill,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: card?.colorTheme.primary ??
                              AstralithColors.skyCyan,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bill.title,
                              style: const TextStyle(
                                color: AstralithColors.pureWhite,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Day ${bill.dueDayOfMonth} · ${card?.label ?? ''}',
                              style: const TextStyle(
                                color: AstralithColors.mutedDarkText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatInline(
                          amount,
                          currency: state.displayCurrency,
                        ),
                        style: AstralithTheme.numericStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _showProfileSettingsSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AstralithColors.charcoalBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AstralithTheme.sheetRadius),
        ),
      ),
      builder: (_) => const _ProfileSettingsSheet(),
    );
  }
}

class _QuickActionPill extends StatelessWidget {
  const _QuickActionPill({
    required this.label,
    required this.icon,
    required this.isPrimary,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isPrimary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isPrimary ? AstralithColors.pureWhite : const Color(0xFF222227),
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: isPrimary
                ? null
                : Border.all(color: Colors.white.withOpacity(0.12), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isPrimary
                    ? AstralithColors.obsidianBg
                    : AstralithColors.pureWhite,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isPrimary
                      ? AstralithColors.obsidianBg
                      : AstralithColors.pureWhite,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileSettingsSheet extends ConsumerWidget {
  const _ProfileSettingsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final syncState = ref.watch(cloudSyncProvider);
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;
    final notifier = ref.read(astralithProvider.notifier);

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 32),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            s.profileSettings,
            style: const TextStyle(
              color: AstralithColors.pureWhite,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),

          // Language Switcher (EN / ID)
          Text(
            s.language,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ChoiceTile(
                  label: 'English (EN)',
                  selected: state.user.languageCode == 'en',
                  onTap: () => notifier.setLanguage('en'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChoiceTile(
                  label: 'Bahasa Indonesia (ID)',
                  selected: state.user.languageCode == 'id',
                  onTap: () => notifier.setLanguage('id'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Currency Switcher (USD / IDR)
          Text(
            s.currency,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ChoiceTile(
                  label: 'USD (\$)',
                  selected: state.user.primaryCurrency == 'USD',
                  onTap: () => notifier.setPrimaryCurrency('USD'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ChoiceTile(
                  label: 'IDR (Rp)',
                  selected: state.user.primaryCurrency == 'IDR',
                  onTap: () => notifier.setPrimaryCurrency('IDR'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Security Section (PIN & Biometrics)
          Text(
            s.security,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: AstralithColors.glassFill,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(
                    s.pinLock,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  value: state.user.hasPin,
                  activeColor: AstralithColors.vibrantGreen,
                  onChanged: (enabled) async {
                    AstralithHaptics.light();
                    if (enabled) {
                      Navigator.of(context).pop();
                      await Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PinLockScreen(
                            mode: PinLockMode.setup,
                          ),
                        ),
                      );
                    } else {
                      await notifier.disablePin();
                    }
                  },
                ),
                if (state.user.hasPin)
                  SwitchListTile(
                    title: Text(
                      s.biometricLock,
                      style: const TextStyle(
                        color: AstralithColors.pureWhite,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    value: state.user.biometricEnabled,
                    activeColor: AstralithColors.vibrantGreen,
                    onChanged: (enabled) async {
                      AstralithHaptics.light();
                      await notifier.setBiometricEnabled(enabled);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Phase 3: Cloud Sync & Home Widget Tiles
          Container(
            decoration: BoxDecoration(
              color: AstralithColors.glassFill,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.cloud_sync_rounded,
                    color: AstralithColors.skyCyan,
                  ),
                  title: Text(
                    s.cloudSync,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    syncState.isSignedIn
                        ? (syncState.userEmail ?? s.synced)
                        : (syncState.status == SyncStatus.unconfigured
                            ? s.notConfigured
                            : s.offlineMode),
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 12,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: AstralithColors.mutedDarkText,
                  ),
                  onTap: () {
                    AstralithHaptics.light();
                    Navigator.of(context).pop();
                    showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const CloudSyncSheet(),
                    );
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                ListTile(
                  leading: const Icon(
                    Icons.widgets_rounded,
                    color: AstralithColors.solarYellow,
                  ),
                  title: Text(
                    s.homeWidgetTitle,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: Text(
                    s.refreshWidget,
                    style: const TextStyle(
                      color: AstralithColors.mintEmerald,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () async {
                    AstralithHaptics.medium();
                    await notifier.refreshHomeWidget();
                    if (context.mounted) {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(s.homeWidgetSynced),
                          backgroundColor: AstralithColors.darkSurfaceElevated,
                        ),
                      );
                    }
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: AstralithColors.errorRed,
                  ),
                  title: Text(
                    s.signOutAccount,
                    style: const TextStyle(
                      color: AstralithColors.errorRed,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: state.user.isGoogleUser
                      ? Text(
                          '${s.connectedViaGoogle} · ${state.user.email ?? ''}',
                          style: const TextStyle(
                            color: AstralithColors.mutedDarkText,
                            fontSize: 11.5,
                          ),
                        )
                      : null,
                  onTap: () async {
                    AstralithHaptics.medium();
                    Navigator.of(context).pop();
                    await notifier.signOutAccount();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        AstralithHaptics.light();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? AstralithColors.pureWhite : AstralithColors.glassFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AstralithColors.pureWhite
                : AstralithColors.glassBorder,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected
                ? AstralithColors.obsidianBg
                : AstralithColors.pureWhite,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
