import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../services/cloud_sync_service.dart';
import '../../state/astralith_providers.dart';
import '../notifications/notifications_sheet.dart';
import '../recipients/recipients_screen.dart';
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
    final unreadCount = state.unreadNotificationCount;

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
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
                                        const AstralithIcon(
                                          AwesomeIcon.verify,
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
                        _showNotificationsSheet(context);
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
                            alignment: Alignment.center,
                            child: AstralithIcon(
                              unreadCount > 0
                                  ? AwesomeIcon.notificationBing
                                  : AwesomeIcon.notification,
                              color: AstralithColors.pureWhite,
                              size: 21,
                            ),
                          ),
                          if (unreadCount > 0)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                decoration: BoxDecoration(
                                  color: state.budgetAlerts
                                          .any((a) => a.isExceeded)
                                      ? AstralithColors.errorRed
                                      : AstralithColors.solarYellow,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AstralithColors.obsidianBg,
                                    width: 1.5,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  unreadCount > 9 ? '9+' : '$unreadCount',
                                  style: TextStyle(
                                    color: state.budgetAlerts
                                            .any((a) => a.isExceeded)
                                        ? AstralithColors.pureWhite
                                        : AstralithColors.obsidianBg,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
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
                            GestureDetector(
                              onTap: () {
                                if (state.totalActiveBalance.abs() >= 1e6) {
                                  AstralithHaptics.light();
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${s.totalBalance}: ${CurrencyFormatter.formatInline(state.totalActiveBalance, currency: state.displayCurrency)}',
                                          textAlign: TextAlign.center,
                                          style: AstralithTheme.numericStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        duration: const Duration(seconds: 2),
                                        behavior: SnackBarBehavior.floating,
                                        backgroundColor: const Color(0xEE232327),
                                        margin: const EdgeInsets.fromLTRB(
                                          36,
                                          0,
                                          36,
                                          92,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(22),
                                        ),
                                      ),
                                    );
                                }
                              },
                              child: AstralithMoneyText(
                                amount: state.totalActiveBalance,
                                currency: state.displayCurrency,
                                languageCode: state.user.languageCode,
                                compact: true,
                                fontSize: 38,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                // "Send" white pill + arrow icon
                                _QuickActionPill(
                                  label: s.send,
                                  icon: AwesomeIcon.send,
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
                                  icon: AwesomeIcon.receive,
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
                  languageCode: state.user.languageCode,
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
            languageCode: state.user.languageCode,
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

  void _showNotificationsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NotificationsSheet(
        onOpenInsights: onNavigateToInsights,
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
  final AwesomeIcon icon;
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
              AstralithIcon(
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

          // Smooth Responsive Language Switcher (English / Indonesia)
          Text(
            s.language,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SmoothSegmentedControl(
            labels: const ['English', 'Indonesia'],
            awesomeIcons: const [AwesomeIcon.global, AwesomeIcon.translate],
            selectedIndex: state.user.languageCode == 'id' ? 1 : 0,
            onChanged: (i) => notifier.setLanguage(i == 1 ? 'id' : 'en'),
          ),
          const SizedBox(height: 18),

          // Smooth Responsive Currency Switcher (USD / IDR)
          Text(
            s.currency,
            style: const TextStyle(
              color: AstralithColors.mutedDarkText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          SmoothSegmentedControl(
            labels: const ['USD (\$)', 'IDR (Rp)'],
            awesomeIcons: const [AwesomeIcon.dollar, AwesomeIcon.money],
            selectedIndex: state.user.primaryCurrency == 'IDR' ? 1 : 0,
            onChanged: (i) => notifier.setPrimaryCurrency(i == 1 ? 'IDR' : 'USD'),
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

          // Cloud Sync & Sign Out Tiles (Home Screen Widget removed)
          Container(
            decoration: BoxDecoration(
              color: AstralithColors.glassFill,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.cloudSync,
                    size: 22,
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
                  trailing: const AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 18,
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
                  leading: const AstralithIcon(
                    AwesomeIcon.logout,
                    size: 22,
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
