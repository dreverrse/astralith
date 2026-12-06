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
import '../../state/astralith_providers.dart';
import '../debts/debts_screen.dart';
import '../goals/savings_goals_screen.dart';
import '../legal/privacy_policy_sheet.dart';
import '../notifications/notifications_sheet.dart';
import '../recipients/recipients_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';
import '../security/pin_lock_screen.dart';
import '../sync/cloud_sync_sheet.dart';
import '../transfer/send_request_sheet.dart';
import '../update/app_update_sheet.dart';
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
    final hasAppUpdate = ref.watch(appUpdateProvider).hasUpdate;
    final unreadCount = state.unreadNotificationCount + (hasAppUpdate ? 1 : 0);

    return Stack(
      children: [
        const Positioned.fill(child: AmbientAuroraBackdrop()),
        SafeArea(
          left: false,
          right: false,
          bottom: false,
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

                // 2. Balance Hero Section + Peeking Card Stack flush against right screen edge
                SizedBox(
                  width: double.infinity,
                  height: 162,
                  child: Stack(
                    clipBehavior: Clip.hardEdge,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 20, right: 92, top: 6),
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
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: AstralithMoneyText(
                                  amount: state.totalActiveBalance,
                                  currency: state.displayCurrency,
                                  languageCode: state.user.languageCode,
                                  compact: true,
                                  fontSize: 38,
                                ),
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
          const SizedBox(height: 14),

          // Interactive Profile Card (Tap Avatar to Change Photo + Edit Name)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AstralithColors.glassFill,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AstralithColors.glassBorder),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () {
                    AstralithHaptics.light();
                    _showPhotoPickerOptions(context, ref, state);
                  },
                  child: UserAvatar(
                    name: state.user.name,
                    avatarUrl: state.user.avatarUrl,
                    size: 58,
                    showEditBadge: true,
                  ),
                ),
                const SizedBox(width: 14),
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
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (state.user.isGoogleUser) ...[
                            const SizedBox(width: 6),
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
                          color: AstralithColors.mutedDarkText,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 5),
                      GestureDetector(
                        onTap: () {
                          AstralithHaptics.light();
                          _showPhotoPickerOptions(context, ref, state);
                        },
                        child: Text(
                          s.changePhoto,
                          style: const TextStyle(
                            color: AstralithColors.solarYellow,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () {
                    AstralithHaptics.light();
                    _showEditNameDialog(context, ref, state);
                  },
                  icon: const AstralithIcon(
                    AwesomeIcon.edit,
                    size: 19,
                    color: AstralithColors.mutedDarkText,
                  ),
                ),
              ],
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
                        ? '${s.synced} · ${syncState.userEmail ?? state.user.email ?? ''}'
                        : (syncState.status == SyncStatus.unconfigured
                            ? s.notConfigured
                            : s.offlineMode),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: syncState.isSignedIn
                          ? AstralithColors.vibrantGreen
                          : AstralithColors.mutedDarkText,
                      fontSize: 12,
                      fontWeight: syncState.isSignedIn
                          ? FontWeight.w600
                          : FontWeight.w400,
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
                Builder(
                  builder: (_) {
                    final updateState = ref.watch(appUpdateProvider);
                    final hasUpdate = updateState.hasUpdate;
                    final latestVer = updateState.lastResult?.release?.version;
                    return ListTile(
                      leading: AstralithIcon(
                        AwesomeIcon.sparkle,
                        size: 22,
                        color: hasUpdate
                            ? AstralithColors.vibrantGreen
                            : AstralithColors.solarYellow,
                      ),
                      title: Text(
                        s.appUpdates,
                        style: const TextStyle(
                          color: AstralithColors.pureWhite,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        hasUpdate && latestVer != null
                            ? '${s.updateAvailable} · v$latestVer'
                            : 'v${updateState.installedVersion} · ${s.checkForUpdates}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: hasUpdate
                              ? AstralithColors.vibrantGreen
                              : AstralithColors.mutedDarkText,
                          fontSize: 12,
                          fontWeight:
                              hasUpdate ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                      trailing: hasUpdate
                          ? Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AstralithColors.vibrantGreen
                                    .withOpacity(0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  color: AstralithColors.vibrantGreen,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            )
                          : const AstralithIcon(
                              AwesomeIcon.arrowRight,
                              size: 18,
                              color: AstralithColors.mutedDarkText,
                            ),
                      onTap: () {
                        AstralithHaptics.light();
                        final rootNav = Navigator.of(context);
                        rootNav.pop();
                        ref.read(appUpdateProvider.notifier).checkForUpdates(
                              languageCode: state.user.languageCode,
                            );
                        showModalBottomSheet(
                          context: rootNav.context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const AppUpdateSheet(),
                        );
                      },
                    );
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                // Smart Tools: Receipt Scanner, Savings Goals, Debts & Receivables
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.receipt,
                    size: 22,
                    color: AstralithColors.solarYellow,
                  ),
                  title: Text(
                    s.scanReceipt,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 18,
                    color: AstralithColors.mutedDarkText,
                  ),
                  onTap: () {
                    AstralithHaptics.light();
                    final nav = Navigator.of(context);
                    nav.pop();
                    showModalBottomSheet(
                      context: nav.context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const ReceiptScannerSheet(),
                    );
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.sparkle,
                    size: 22,
                    color: AstralithColors.vibrantGreen,
                  ),
                  title: Text(
                    s.savingsGoals,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 18,
                    color: AstralithColors.mutedDarkText,
                  ),
                  onTap: () {
                    AstralithHaptics.light();
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(
                      MaterialPageRoute(
                        builder: (_) => const SavingsGoalsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.people,
                    size: 22,
                    color: AstralithColors.skyCyan,
                  ),
                  title: Text(
                    s.debtsAndLoans,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 18,
                    color: AstralithColors.mutedDarkText,
                  ),
                  onTap: () {
                    AstralithHaptics.light();
                    final nav = Navigator.of(context);
                    nav.pop();
                    nav.push(
                      MaterialPageRoute(
                        builder: (_) => const DebtsScreen(),
                      ),
                    );
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                // Native Smart Daily Reminders
                Builder(
                  builder: (_) {
                    final reminder = ref.watch(reminderProvider);
                    return Column(
                      children: [
                        SwitchListTile(
                          secondary: const AstralithIcon(
                            AwesomeIcon.notificationBing,
                            size: 22,
                            color: AstralithColors.solarYellow,
                          ),
                          title: Text(
                            s.smartReminders,
                            style: const TextStyle(
                              color: AstralithColors.pureWhite,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            reminder.enabled
                                ? '${s.reminderTime}: ${reminder.formattedTime}'
                                : s.smartRemindersDesc,
                            style: const TextStyle(
                              color: AstralithColors.mutedDarkText,
                              fontSize: 12,
                            ),
                          ),
                          value: reminder.enabled,
                          activeColor: AstralithColors.vibrantGreen,
                          onChanged: (enabled) async {
                            AstralithHaptics.light();
                            await ref.read(reminderProvider.notifier).toggle(
                                  enabled,
                                  languageCode: state.user.languageCode,
                                );
                          },
                        ),
                        if (reminder.enabled)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () async {
                                      final picked = await showTimePicker(
                                        context: context,
                                        initialTime: TimeOfDay(
                                          hour: reminder.hour,
                                          minute: reminder.minute,
                                        ),
                                      );
                                      if (picked != null) {
                                        await ref
                                            .read(reminderProvider.notifier)
                                            .setTime(
                                              hour: picked.hour,
                                              minute: picked.minute,
                                              languageCode:
                                                  state.user.languageCode,
                                            );
                                      }
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor:
                                          AstralithColors.pureWhite,
                                      side: BorderSide(
                                        color: Colors.white.withOpacity(0.16),
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: Text(
                                      '${s.reminderTime} (${reminder.formattedTime})',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () async {
                                    AstralithHaptics.light();
                                    await ref
                                        .read(reminderProvider.notifier)
                                        .sendTest(
                                          languageCode: state.user.languageCode,
                                        );
                                  },
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        AstralithColors.vibrantGreen,
                                    side: BorderSide(
                                      color: AstralithColors.vibrantGreen
                                          .withOpacity(0.45),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Text(
                                    s.testNotification,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const Divider(height: 1, color: AstralithColors.glassBorder),
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.shieldTick,
                    size: 22,
                    color: AstralithColors.mutedDarkText,
                  ),
                  title: Text(
                    s.privacyPolicy,
                    style: const TextStyle(
                      color: AstralithColors.pureWhite,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: const AstralithIcon(
                    AwesomeIcon.arrowRight,
                    size: 18,
                    color: AstralithColors.mutedDarkText,
                  ),
                  onTap: () {
                    AstralithHaptics.light();
                    final nav = Navigator.of(context);
                    nav.pop();
                    showModalBottomSheet(
                      context: nav.context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => PrivacyPolicySheet(
                        languageCode: state.user.languageCode,
                      ),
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
                const Divider(height: 1, color: AstralithColors.glassBorder),
                ListTile(
                  leading: const AstralithIcon(
                    AwesomeIcon.trash,
                    size: 22,
                    color: AstralithColors.errorRed,
                  ),
                  title: Text(
                    s.deleteAccountPermanently,
                    style: const TextStyle(
                      color: AstralithColors.errorRed,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () {
                    AstralithHaptics.medium();
                    _confirmDeleteAccountPermanently(context, ref, state);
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
            content: Column(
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
