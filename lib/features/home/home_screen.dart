import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/theme/astralith_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/ambient_aurora_backdrop.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_money_text.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../core/widgets/smooth_segmented_control.dart';
import '../../core/widgets/user_avatar.dart';
import '../../services/cloud_sync_service.dart';
import '../../services/cosmic_rank_service.dart';
import '../../services/privacy_mode_service.dart';
import '../../state/astralith_providers.dart';
import '../astra_ai/astra_ai_screen.dart';
import '../legal/privacy_policy_sheet.dart';
import '../notifications/notifications_sheet.dart';
import '../recipients/recipients_screen.dart';
import '../scanner/in_app_receipt_camera_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';
import '../security/pin_lock_screen.dart';
import '../sync/cloud_sync_sheet.dart';
import '../transfer/send_request_sheet.dart';
import '../update/app_update_sheet.dart';
import 'widgets/cosmic_rank_sheet.dart';
import 'widgets/market_ticker_banner.dart';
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
    this.onReplayTutorial,
    this.profileKey,
    this.scanKey,
    this.quickActionsKey,
    this.transactionsHeaderKey,
  });

  final VoidCallback onNavigateToCards;
  final VoidCallback onNavigateToInsights;
  final VoidCallback? onReplayTutorial;
  final Key? profileKey;
  final Key? scanKey;
  final Key? quickActionsKey;
  final Key? transactionsHeaderKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    if (state == null) {
      return const Center(
        child: CircularProgressIndicator(color: AstralithColors.solarYellow),
      );
    }

    final s = state.strings;
    final cosmicRank = CosmicRankService.evaluate(state.transactions);
    final privacyMode = ref.watch(privacyModeProvider);
    final hasAppUpdate = ref.watch(appUpdateProvider).hasUpdate;
    final unreadAnnouncements = ref
        .watch(announcementsProvider)
        .where(
          (a) =>
              !state.dismissedNotificationIds.contains('ann_${a.id}') &&
              !state.readNotificationIds.contains('ann_${a.id}'),
        )
        .length;
    final unreadCount =
        state.unreadNotificationCount + (hasAppUpdate ? 1 : 0) + unreadAnnouncements;

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
        Positioned.fill(
          child: SafeArea(
            left: false,
            right: false,
            bottom: false,
            child: RefreshIndicator(
              color: AstralithColors.solarYellow,
              backgroundColor: const Color(0xFF1F1F24),
              displacement: 32,
              edgeOffset: 4,
              onRefresh: () => _handlePullToRefresh(context, ref, state),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              // 1. Top Bar: Profile Avatar (left) + Notification Bell (right)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        key: profileKey,
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          AstralithHaptics.light();
                          _showProfileSettingsSheet(context, ref);
                        },
                        child: Row(
                          children: [
                            UserAvatar(
                              name: state.user.name,
                              avatarUrl: state.user.avatarUrl,
                              size: 42,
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
                                  CosmicRankMiniPill(
                                    progress: cosmicRank,
                                    languageCode: state.user.languageCode,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => CosmicRankSheet(
                                          progress: cosmicRank,
                                          languageCode: state.user.languageCode,
                                          userName: state.user.name,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: s.scanReceipt,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () async {
                          AstralithHaptics.light();
                          final nav = Navigator.of(context);
                          final capturedPath = await nav.push<String>(
                            MaterialPageRoute(
                              builder: (_) => InAppReceiptCameraScreen(
                                languageCode: state.user.languageCode,
                              ),
                            ),
                          );
                          if (capturedPath != null &&
                              capturedPath.isNotEmpty &&
                              context.mounted) {
                            showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.transparent,
                              builder: (_) => ReceiptScannerSheet(
                                initialImagePath: capturedPath,
                              ),
                            );
                          }
                        },
                        child: Container(
                          key: scanKey,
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
                          child: const AstralithIcon(
                            AwesomeIcon.receipt,
                            color: AstralithColors.solarYellow,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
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

                // Demo Mode Compact Banner (1-tap exit to Login/Register)
                if (state.user.isDemoMode)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AstralithColors.solarYellow.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AstralithColors.solarYellow.withOpacity(0.32),
                        ),
                      ),
                      child: Row(
                        children: [
                          const AstralithIcon(
                            AwesomeIcon.sparkle,
                            size: 14,
                            color: AstralithColors.solarYellow,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.demoModeActive,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AstralithColors.solarYellow,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () async {
                              AstralithHaptics.medium();
                              await ref
                                  .read(astralithProvider.notifier)
                                  .signOutAccount();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AstralithColors.pureWhite,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                s.exitDemoAndSignIn,
                                style: const TextStyle(
                                  color: AstralithColors.obsidianBg,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // 2. Balance Hero Section + Peeking Card Stack flush against right screen edge
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 162),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 20, right: 86, top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  s.totalBalance,
                                  style: const TextStyle(
                                    color: AstralithColors.mutedDarkText,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    AstralithHaptics.light();
                                    ref
                                        .read(privacyModeProvider.notifier)
                                        .toggle();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    child: AstralithIcon(
                                      privacyMode
                                          ? AwesomeIcon.eyeSlash
                                          : AwesomeIcon.eye,
                                      size: 16,
                                      color: privacyMode
                                          ? AstralithColors.solarYellow
                                          : AstralithColors.mutedDarkText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            GestureDetector(
                              onTap: () {
                                if (privacyMode) {
                                  AstralithHaptics.light();
                                  ref
                                      .read(privacyModeProvider.notifier)
                                      .toggle();
                                  return;
                                }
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
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: privacyMode
                                    ? Text(
                                        PrivacyModeService.maskedAmount(
                                          state.displayCurrency,
                                        ),
                                        style: AstralithTheme.numericStyle(
                                          fontSize: 34,
                                          fontWeight: FontWeight.w800,
                                          color: AstralithColors.pureWhite,
                                        ),
                                      )
                                    : AstralithMoneyText(
                                        amount: state.totalActiveBalance,
                                        currency: state.displayCurrency,
                                        languageCode: state.user.languageCode,
                                        compact: true,
                                        fontSize: 38,
                                      ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              key: quickActionsKey,
                              children: [
                                // "Catat" (Record Expense / Income directly) white pill
                                Flexible(
                                  child: _QuickActionPill(
                                    label: s.recordAction,
                                    icon: AwesomeIcon.edit,
                                    isPrimary: true,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      if (state.cards.isEmpty) {
                                        onNavigateToCards();
                                        return;
                                      }
                                      showModalBottomSheet(
                                        context: context,
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        backgroundColor: Colors.transparent,
                                        barrierColor:
                                            Colors.black.withOpacity(0.55),
                                        builder: (_) => const SendRequestSheet(
                                          initialMode: TransferMode.cashExpense,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 6),
                                // "Transfer" (Move between wallets / contacts) translucent glass pill
                                Flexible(
                                  child: _QuickActionPill(
                                    label: s.transferAction,
                                    icon: AwesomeIcon.swap,
                                    isPrimary: false,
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
                                ),
                                const SizedBox(width: 6),
                                // Astra AI Chat Assistant Button
                                Tooltip(
                                  message: 'Astra AI',
                                  child: Material(
                                    color: Colors.transparent,
                                    borderRadius: BorderRadius.circular(24),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(24),
                                      onTap: () {
                                        AstralithHaptics.light();
                                        Navigator.of(context).push(
                                          AstralithPageRoute(
                                            builder: (_) =>
                                                const AstraAiScreen(),
                                          ),
                                        );
                                      },
                                      child: Container(
                                        height: 40,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 11,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              AstralithColors.solarYellow
                                                  .withOpacity(0.24),
                                              AstralithColors.astralViolet
                                                  .withOpacity(0.28),
                                            ],
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(24),
                                          border: Border.all(
                                            color: AstralithColors.solarYellow
                                                .withOpacity(0.55),
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AstralithIcon(
                                              AwesomeIcon.sparkle,
                                              size: 15,
                                              color:
                                                  AstralithColors.solarYellow,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'AI',
                                              style: TextStyle(
                                                color:
                                                    AstralithColors.pureWhite,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.3,
                                              ),
                                            ),
                                          ],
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
                      Positioned(
                        right: 0,
                        top: 0,
                        child: PeekingCardStack(
                          cards: state.cards,
                          displayCurrency: state.displayCurrency,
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
                  hideAmounts: privacyMode,
                  onTap: () {
                    AstralithHaptics.light();
                    onNavigateToInsights();
                  },
                ),

                const SizedBox(height: 8),

                // 3b. Real-Time Market Ticker Banner (Gold, BTC, ETH, IDX & US Stocks)
                MarketTickerBanner(
                  displayCurrency: state.displayCurrency,
                  languageCode: state.user.languageCode,
                ),
                  ],
                ),
              ),
            ),
          ),
        ),

          // 4. Transactions Draggable Pure-White Bottom Sheet
          TransactionsBottomSheet(
            transactions: state.transactions,
            cardsById: state.cardsById,
            displayCurrency: state.displayCurrency,
            languageCode: state.user.languageCode,
            strings: s,
            hideAmounts: privacyMode,
            headerKey: transactionsHeaderKey,
            onPullDownRefresh: () => _handlePullToRefresh(context, ref, state),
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

  Future<void> _handlePullToRefresh(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    AstralithHaptics.light();
    final started = DateTime.now();
    final syncSnapshot = ref.read(cloudSyncProvider);
    bool syncedCloud = false;

    if (!state.user.isDemoMode &&
        syncSnapshot.isConfigured &&
        syncSnapshot.isSignedIn) {
      try {
        await ref.read(cloudSyncProvider.notifier).syncNow(
              pushLocalAsSourceOfTruth: true,
              pullRemote: false,
            );
        syncedCloud = ref.read(cloudSyncProvider).status == SyncStatus.synced;
      } catch (_) {
        // Keep local refresh resilient when offline
      }
    }

    await ref.read(astralithProvider.notifier).refreshFromLocalDb();
    ref
        .read(appUpdateProvider.notifier)
        .checkForUpdates(languageCode: state.user.languageCode);
    ref.read(announcementsProvider.notifier).refresh();
    ref.read(marketTickerProvider.notifier).refresh();

    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (elapsed < 420) {
      await Future<void>.delayed(Duration(milliseconds: 420 - elapsed));
    }

    AstralithHaptics.success();
    if (!context.mounted) return;
    final s = state.strings;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const AstralithIcon(
                AwesomeIcon.tickCircle,
                size: 16,
                color: AstralithColors.vibrantGreen,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  syncedCloud ? s.homeSyncedRefresh : s.homeRefreshed,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          duration: const Duration(milliseconds: 1600),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xEE1F1F25),
          margin: const EdgeInsets.fromLTRB(56, 0, 56, 94),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withOpacity(0.14)),
          ),
        ),
      );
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
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProfileSettingsSheet(
        onReplayTutorial: onReplayTutorial,
      ),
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
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: isPrimary
                ? null
                : Border.all(color: Colors.white.withOpacity(0.12), width: 1),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AstralithIcon(
                  icon,
                  size: 15,
                  color: isPrimary
                      ? AstralithColors.obsidianBg
                      : AstralithColors.pureWhite,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    color: isPrimary
                        ? AstralithColors.obsidianBg
                        : AstralithColors.pureWhite,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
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

class _ProfileSettingsSheet extends ConsumerWidget {
  const _ProfileSettingsSheet({this.onReplayTutorial});

  final VoidCallback? onReplayTutorial;

  Future<void> _pickProfilePhoto(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
    String updatedMsg,
  ) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (picked == null) return;
      await ref
          .read(astralithProvider.notifier)
          .updateProfilePhoto(picked.path);
      AstralithHaptics.success();
      if (context.mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(updatedMsg),
              backgroundColor: AstralithColors.vibrantGreen,
              duration: const Duration(seconds: 2),
            ),
          );
      }
    } catch (_) {
      AstralithHaptics.error();
    }
  }

  void _showPhotoPickerOptions(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) {
    final s = state.strings;
    final hasPhoto =
        state.user.avatarUrl != null && state.user.avatarUrl!.isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F1F24),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                s.changePhoto,
                style: const TextStyle(
                  color: AstralithColors.pureWhite,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const AstralithIcon(
                  AwesomeIcon.user,
                  size: 21,
                  color: AstralithColors.solarYellow,
                ),
                title: Text(
                  s.chooseFromGallery,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickProfilePhoto(
                    context,
                    ref,
                    ImageSource.gallery,
                    s.photoUpdated,
                  );
                },
              ),
              ListTile(
                leading: const AstralithIcon(
                  AwesomeIcon.sparkle,
                  size: 21,
                  color: AstralithColors.skyCyan,
                ),
                title: Text(
                  s.takePhoto,
                  style: const TextStyle(
                    color: AstralithColors.pureWhite,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  _pickProfilePhoto(
                    context,
                    ref,
                    ImageSource.camera,
                    s.photoUpdated,
                  );
                },
              ),
              if (hasPhoto)
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.trash,
                    size: 21,
                    color: AstralithColors.errorRed,
                  ),
                  title: Text(
                    s.removePhoto,
                    style: const TextStyle(
                      color: AstralithColors.errorRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    AstralithHaptics.light();
                    await ref
                        .read(astralithProvider.notifier)
                        .updateProfilePhoto(null);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showEditNameDialog(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    final s = state.strings;
    final ctrl = TextEditingController(text: state.user.name);
    await showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: const Color(0xFF1F1F24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          s.editProfile,
          style: const TextStyle(
            color: AstralithColors.pureWhite,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(
            color: AstralithColors.pureWhite,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            labelText: s.fullName,
            labelStyle: const TextStyle(color: AstralithColors.mutedDarkText),
            filled: true,
            fillColor: Colors.black.withOpacity(0.28),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: Text(
              s.cancel,
              style: const TextStyle(color: AstralithColors.mutedDarkText),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final next = ctrl.text.trim();
              if (next.isEmpty) return;
              AstralithHaptics.medium();
              Navigator.of(dlgCtx).pop();
              await ref
                  .read(astralithProvider.notifier)
                  .updateProfileName(next, state.user.handle);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AstralithColors.solarYellow,
              foregroundColor: AstralithColors.obsidianBg,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              s.save,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    ctrl.dispose();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(astralithProvider).valueOrNull;
    final syncState = ref.watch(cloudSyncProvider);
    if (state == null) return const SizedBox.shrink();
    final s = state.strings;
    final isId = state.user.languageCode == 'id';
    final notifier = ref.read(astralithProvider.notifier);
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: screenHeight * 0.90,
          maxWidth: 520,
        ),
        child: Container(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF17171D), Color(0xFF0F0F13)],
            ),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AstralithTheme.sheetRadius),
            ),
            border: Border(
              top: BorderSide(color: Colors.white.withOpacity(0.14)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final hPad = compact ? 16.0 : 20.0;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pinned Drag Handle + Header Row
                    Padding(
                      padding: EdgeInsets.fromLTRB(hPad, 12, hPad - 4, 10),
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
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    s.profileSettings,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: AstralithColors.pureWhite,
                                      fontSize: compact ? 18.5 : 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.3,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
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

                    Divider(
                      height: 1,
                      color: Colors.white.withOpacity(0.07),
                    ),

                    // Smooth Scrollable Settings Body
                    Flexible(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Interactive Profile Card
                            Container(
                              padding: EdgeInsets.all(compact ? 12 : 14),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF212128),
                                    Color(0xFF17171C),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.11),
                                ),
                              ),
                              child: Row(
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      AstralithHaptics.light();
                                      _showPhotoPickerOptions(
                                        context,
                                        ref,
                                        state,
                                      );
                                    },
                                    child: UserAvatar(
                                      name: state.user.name,
                                      avatarUrl: state.user.avatarUrl,
                                      size: compact ? 52 : 58,
                                      showEditBadge: true,
                                    ),
                                  ),
                                  SizedBox(width: compact ? 11 : 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                state.user.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color:
                                                      AstralithColors.pureWhite,
                                                  fontSize: compact ? 15 : 16,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                            if (state.user.isGoogleUser) ...[
                                              const SizedBox(width: 5),
                                              const AstralithIcon(
                                                AwesomeIcon.verify,
                                                size: 15,
                                                color: AstralithColors.skyCyan,
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          state.user.email ?? state.user.handle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color:
                                                AstralithColors.mutedDarkText,
                                            fontSize: 12,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        GestureDetector(
                                          onTap: () {
                                            AstralithHaptics.light();
                                            _showPhotoPickerOptions(
                                              context,
                                              ref,
                                              state,
                                            );
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AstralithColors.solarYellow
                                                  .withOpacity(0.14),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              s.changePhoto,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color:
                                                    AstralithColors.solarYellow,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Material(
                                    color: Colors.white.withOpacity(0.07),
                                    borderRadius: BorderRadius.circular(13),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(13),
                                      onTap: () {
                                        AstralithHaptics.light();
                                        _showEditNameDialog(
                                          context,
                                          ref,
                                          state,
                                        );
                                      },
                                      child: const SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: Center(
                                          child: AstralithIcon(
                                            AwesomeIcon.edit,
                                            size: 18,
                                            color: AstralithColors.pureWhite,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 2. Preferences Group (Language & Currency)
                            _SettingsSectionLabel(
                              text: isId ? 'Preferensi' : 'Preferences',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: EdgeInsets.all(compact ? 12 : 14),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1A20),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.08),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.language,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SmoothSegmentedControl(
                                    height: 42,
                                    labels: const ['English', 'Indonesia'],
                                    awesomeIcons: const [
                                      AwesomeIcon.global,
                                      AwesomeIcon.translate,
                                    ],
                                    selectedIndex:
                                        state.user.languageCode == 'id' ? 1 : 0,
                                    onChanged: (i) => notifier
                                        .setLanguage(i == 1 ? 'id' : 'en'),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    s.currency,
                                    style: const TextStyle(
                                      color: AstralithColors.mutedDarkText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SmoothSegmentedControl(
                                    height: 42,
                                    labels: const ['USD (\$)', 'IDR (Rp)'],
                                    awesomeIcons: const [
                                      AwesomeIcon.dollar,
                                      AwesomeIcon.money,
                                    ],
                                    selectedIndex:
                                        state.user.primaryCurrency == 'IDR'
                                            ? 1
                                            : 0,
                                    onChanged: (i) =>
                                        notifier.setPrimaryCurrency(
                                      i == 1 ? 'IDR' : 'USD',
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 3. Security & Reminders Group
                            _SettingsSectionLabel(
                              text: isId
                                  ? 'Keamanan & Pengingat'
                                  : 'Security & Reminders',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1A20),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.08),
                                ),
                              ),
                              child: Column(
                                children: [
                                  _SettingsSwitchRow(
                                    icon: AwesomeIcon.lock,
                                    iconColor: AstralithColors.vibrantGreen,
                                    title: s.pinLock,
                                    value: state.user.hasPin,
                                    compact: compact,
                                    onChanged: (enabled) async {
                                      AstralithHaptics.light();
                                      if (enabled) {
                                        final rootNav = Navigator.of(context);
                                        rootNav.pop();
                                        await rootNav.push(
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
                                  if (state.user.hasPin) ...[
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: Colors.white.withOpacity(0.07),
                                    ),
                                    _SettingsSwitchRow(
                                      icon: AwesomeIcon.fingerprint,
                                      iconColor: AstralithColors.skyCyan,
                                      title: s.biometricLock,
                                      value: state.user.biometricEnabled,
                                      compact: compact,
                                      onChanged: (enabled) async {
                                        AstralithHaptics.light();
                                        await notifier
                                            .setBiometricEnabled(enabled);
                                      },
                                    ),
                                  ],
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: Colors.white.withOpacity(0.07),
                                  ),
                                  Builder(
                                    builder: (_) {
                                      final reminder =
                                          ref.watch(reminderProvider);
                                      return Column(
                                        children: [
                                          _SettingsSwitchRow(
                                            icon: AwesomeIcon.notificationBing,
                                            iconColor:
                                                AstralithColors.solarYellow,
                                            title: s.smartReminders,
                                            subtitle: reminder.enabled
                                                ? '${s.reminderTime}: ${reminder.formattedTime}'
                                                : s.smartRemindersDesc,
                                            value: reminder.enabled,
                                            compact: compact,
                                            onChanged: (enabled) async {
                                              AstralithHaptics.light();
                                              await ref
                                                  .read(
                                                    reminderProvider.notifier,
                                                  )
                                                  .toggle(
                                                    enabled,
                                                    languageCode:
                                                        state.user.languageCode,
                                                  );
                                            },
                                          ),
                                          if (reminder.enabled)
                                            Padding(
                                              padding: EdgeInsets.fromLTRB(
                                                compact ? 12 : 14,
                                                0,
                                                compact ? 12 : 14,
                                                12,
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    flex: 3,
                                                    child: OutlinedButton(
                                                      onPressed: () async {
                                                        final picked =
                                                            await showTimePicker(
                                                          context: context,
                                                          initialTime:
                                                              TimeOfDay(
                                                            hour: reminder.hour,
                                                            minute:
                                                                reminder.minute,
                                                          ),
                                                        );
                                                        if (picked != null) {
                                                          await ref
                                                              .read(
                                                                reminderProvider
                                                                    .notifier,
                                                              )
                                                              .setTime(
                                                                hour:
                                                                    picked.hour,
                                                                minute: picked
                                                                    .minute,
                                                                languageCode: state
                                                                    .user
                                                                    .languageCode,
                                                              );
                                                        }
                                                      },
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        foregroundColor:
                                                            AstralithColors
                                                                .pureWhite,
                                                        side: BorderSide(
                                                          color: Colors.white
                                                              .withOpacity(
                                                            0.16,
                                                          ),
                                                        ),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 10,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                        ),
                                                      ),
                                                      child: FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          '${s.reminderTime} (${reminder.formattedTime})',
                                                          maxLines: 1,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    flex: 2,
                                                    child: OutlinedButton(
                                                      onPressed: () async {
                                                        AstralithHaptics
                                                            .light();
                                                        await ref
                                                            .read(
                                                              reminderProvider
                                                                  .notifier,
                                                            )
                                                            .sendTest(
                                                              languageCode: state
                                                                  .user
                                                                  .languageCode,
                                                            );
                                                      },
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        foregroundColor:
                                                            AstralithColors
                                                                .vibrantGreen,
                                                        side: BorderSide(
                                                          color: AstralithColors
                                                              .vibrantGreen
                                                              .withOpacity(
                                                            0.45,
                                                          ),
                                                        ),
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 10,
                                                          vertical: 10,
                                                        ),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(12),
                                                        ),
                                                      ),
                                                      child: FittedBox(
                                                        fit: BoxFit.scaleDown,
                                                        child: Text(
                                                          s.testNotification,
                                                          maxLines: 1,
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                        ],
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 4. Data & App Group
                            _SettingsSectionLabel(
                              text: isId ? 'Data & Aplikasi' : 'Data & App',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1A20),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.08),
                                ),
                              ),
                              child: Column(
                                children: [
                                  if (!state.user.isDemoMode) ...[
                                    _SettingsActionRow(
                                      icon: AwesomeIcon.cloudSync,
                                      iconColor: AstralithColors.skyCyan,
                                      title: s.cloudSync,
                                      subtitle: syncState.isSignedIn
                                          ? '${s.synced} · ${syncState.userEmail ?? state.user.email ?? ''}'
                                          : (syncState.status ==
                                                  SyncStatus.unconfigured
                                              ? s.notConfigured
                                              : s.offlineMode),
                                      subtitleColor: syncState.isSignedIn
                                          ? AstralithColors.vibrantGreen
                                          : null,
                                      compact: compact,
                                      onTap: () {
                                        AstralithHaptics.light();
                                        final rootNav = Navigator.of(context);
                                        rootNav.pop();
                                        showModalBottomSheet(
                                          context: rootNav.context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (_) =>
                                              const CloudSyncSheet(),
                                        );
                                      },
                                    ),
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: Colors.white.withOpacity(0.07),
                                    ),
                                  ],
                                  Builder(
                                    builder: (_) {
                                      final updateState =
                                          ref.watch(appUpdateProvider);
                                      final hasUpdate = updateState.hasUpdate;
                                      final latestVer = updateState
                                          .lastResult?.release?.version;
                                      return _SettingsActionRow(
                                        icon: AwesomeIcon.sparkle,
                                        iconColor: hasUpdate
                                            ? AstralithColors.vibrantGreen
                                            : AstralithColors.solarYellow,
                                        title: s.appUpdates,
                                        subtitle: hasUpdate && latestVer != null
                                            ? '${s.updateAvailable} · v$latestVer'
                                            : 'v${updateState.installedVersion} · ${s.checkForUpdates}',
                                        subtitleColor: hasUpdate
                                            ? AstralithColors.vibrantGreen
                                            : null,
                                        compact: compact,
                                        trailing: hasUpdate
                                            ? Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AstralithColors
                                                      .vibrantGreen
                                                      .withOpacity(0.18),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: const Text(
                                                  'NEW',
                                                  style: TextStyle(
                                                    color: AstralithColors
                                                        .vibrantGreen,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              )
                                            : null,
                                        onTap: () {
                                          AstralithHaptics.light();
                                          final rootNav = Navigator.of(context);
                                          rootNav.pop();
                                          ref
                                              .read(appUpdateProvider.notifier)
                                              .checkForUpdates(
                                                languageCode:
                                                    state.user.languageCode,
                                              );
                                          showModalBottomSheet(
                                            context: rootNav.context,
                                            isScrollControlled: true,
                                            backgroundColor: Colors.transparent,
                                            builder: (_) =>
                                                const AppUpdateSheet(),
                                          );
                                        },
                                      );
                                    },
                                  ),
                                  if (onReplayTutorial != null) ...[
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: Colors.white.withOpacity(0.07),
                                    ),
                                    _SettingsActionRow(
                                      icon: AwesomeIcon.note,
                                      iconColor: AstralithColors.astralViolet,
                                      title: s.appTutorialTitle,
                                      subtitle: s.appTutorialSubtitle,
                                      compact: compact,
                                      onTap: () {
                                        AstralithHaptics.light();
                                        Navigator.of(context).pop();
                                        onReplayTutorial?.call();
                                      },
                                    ),
                                  ],
                                  Divider(
                                    height: 1,
                                    indent: 58,
                                    color: Colors.white.withOpacity(0.07),
                                  ),
                                  _SettingsActionRow(
                                    icon: AwesomeIcon.shieldTick,
                                    iconColor: AstralithColors.mutedDarkText,
                                    title: s.privacyPolicy,
                                    compact: compact,
                                    onTap: () {
                                      AstralithHaptics.light();
                                      final rootNav = Navigator.of(context);
                                      rootNav.pop();
                                      showModalBottomSheet(
                                        context: rootNav.context,
                                        isScrollControlled: true,
                                        backgroundColor: Colors.transparent,
                                        builder: (_) => PrivacyPolicySheet(
                                          languageCode: state.user.languageCode,
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 18),

                            // 5. Account Actions Group
                            _SettingsSectionLabel(
                              text: isId ? 'Akun' : 'Account',
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A1A20),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AstralithColors.errorRed
                                      .withOpacity(0.18),
                                ),
                              ),
                              child: Column(
                                children: [
                                  _SettingsActionRow(
                                    icon: AwesomeIcon.logout,
                                    iconColor: state.user.isDemoMode
                                        ? AstralithColors.solarYellow
                                        : AstralithColors.novaCoral,
                                    title: state.user.isDemoMode
                                        ? s.exitDemoMode
                                        : s.signOutAccount,
                                    titleColor: state.user.isDemoMode
                                        ? AstralithColors.solarYellow
                                        : AstralithColors.novaCoral,
                                    subtitle: state.user.isDemoMode
                                        ? s.demoModeActive
                                        : (state.user.isGoogleUser
                                            ? '${s.connectedViaGoogle} · ${state.user.email ?? ''}'
                                            : null),
                                    compact: compact,
                                    onTap: () async {
                                      AstralithHaptics.medium();
                                      Navigator.of(context).pop();
                                      await notifier.signOutAccount();
                                    },
                                  ),
                                  if (!state.user.isDemoMode) ...[
                                    Divider(
                                      height: 1,
                                      indent: 58,
                                      color: Colors.white.withOpacity(0.07),
                                    ),
                                    _SettingsActionRow(
                                      icon: AwesomeIcon.trash,
                                      iconColor: AstralithColors.errorRed,
                                      title: s.deleteAccountPermanently,
                                      titleColor: AstralithColors.errorRed,
                                      compact: compact,
                                      onTap: () {
                                        AstralithHaptics.medium();
                                        _confirmDeleteAccountPermanently(
                                          context,
                                          ref,
                                          state,
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteAccountPermanently(
    BuildContext context,
    WidgetRef ref,
    AstralithState state,
  ) async {
    final s = state.strings;
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (dlgCtx, setDlgState) {
          final matches =
              ctrl.text.trim().toUpperCase() == s.deleteConfirmKeyword;
          return AlertDialog(
            backgroundColor: const Color(0xFF1F1F24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: Text(
              s.deleteAccountPermanently,
              style: const TextStyle(
                color: AstralithColors.errorRed,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.deleteAccountWarning,
                    style: const TextStyle(
                      color: AstralithColors.mutedDarkText,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    onChanged: (_) => setDlgState(() {}),
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      hintText: s.deleteConfirmKeyword,
                      hintStyle:
                          const TextStyle(color: AstralithColors.mutedDarkText),
                      filled: true,
                      fillColor: Colors.black.withOpacity(0.3),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dlgCtx).pop(false),
                child: Text(
                  s.cancel,
                  style: const TextStyle(color: AstralithColors.mutedDarkText),
                ),
              ),
              ElevatedButton(
                onPressed: matches ? () => Navigator.of(dlgCtx).pop(true) : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AstralithColors.errorRed,
                  foregroundColor: AstralithColors.pureWhite,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  s.delete,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
        },
      ),
    );
    ctrl.dispose();

    if (confirmed == true) {
      AstralithHaptics.medium();
      if (context.mounted) Navigator.of(context).pop();
      await ref.read(astralithProvider.notifier).deleteAccountPermanently();
    }
  }
}

class _SettingsSectionLabel extends StatelessWidget {
  const _SettingsSectionLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white.withOpacity(0.45),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.titleColor,
    this.subtitleColor,
    this.trailing,
    required this.compact,
    required this.onTap,
  });

  final AwesomeIcon icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final Color? subtitleColor;
  final Widget? trailing;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeSize = compact ? 34.0 : 36.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: compact ? 11 : 13,
          ),
          child: Row(
            children: [
              Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  icon,
                  size: compact ? 17 : 18,
                  color: iconColor,
                ),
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
                        color: titleColor ?? AstralithColors.pureWhite,
                        fontSize: compact ? 13.5 : 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: subtitleColor ?? AstralithColors.mutedDarkText,
                          fontSize: 11.5,
                          fontWeight: subtitleColor != null
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  const AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 16,
                    color: AstralithColors.mutedDarkText,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.value,
    required this.compact,
    required this.onChanged,
  });

  final AwesomeIcon icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final bool value;
  final bool compact;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final badgeSize = compact ? 34.0 : 36.0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onChanged(!value),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 14,
            vertical: compact ? 8 : 10,
          ),
          child: Row(
            children: [
              Container(
                width: badgeSize,
                height: badgeSize,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(
                  icon,
                  size: compact ? 17 : 18,
                  color: iconColor,
                ),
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
                        color: AstralithColors.pureWhite,
                        fontSize: compact ? 13.5 : 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AstralithColors.mutedDarkText,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch.adaptive(
                value: value,
                activeColor: AstralithColors.vibrantGreen,
                onChanged: onChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
