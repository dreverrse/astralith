import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_icon.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../services/ota_patch_service.dart';
import '../../services/telemetry_service.dart';
import '../../state/astralith_providers.dart';
import '../astra_ai/astra_ai_screen.dart';
import '../auth/login_screen.dart';
import '../auth/reset_password_screen.dart';
import '../cards/cards_screen.dart';
import '../home/home_screen.dart';
import '../insights/insights_screen.dart';
import '../onboarding/welcome_onboarding_screen.dart';
import '../recipients/recipients_screen.dart';
import '../scanner/receipt_scanner_sheet.dart';
import '../security/pin_lock_screen.dart';
import '../split_bill/split_bill_screen.dart';
import '../transfer/send_request_sheet.dart';
import '../update/app_update_sheet.dart';
import 'widgets/floating_pill_dock.dart';

/// Ultra-smooth 60/120 FPS Gesture-First App Shell (v2.1.3):
/// - Opens directly into the Login/Register screen when unauthenticated (no separate Welcome page).
/// - Smart Android Back handling (Insights/Cards -> Home; Home -> double-back to exit).
/// - All 3 main tabs stay alive in memory for instant switching.
class AstralithShell extends ConsumerStatefulWidget {
  const AstralithShell({super.key});

  @override
  ConsumerState<AstralithShell> createState() => _AstralithShellState();
}

class _AstralithShellState extends ConsumerState<AstralithShell>
    with WidgetsBindingObserver {
  late final PageController _pageController;
  final ValueNotifier<double> _pagePosition = ValueNotifier<double>(1.0);
  bool _isAnimatingToPage = false;
  bool _didAutoCheckUpdates = false;
  bool _didSendInitialTelemetry = false;
  bool _welcomeChecked = false;
  bool _welcomeSeen = false;
  DateTime? _lastUpdateCheckAt;
  DateTime? _lastBackPressedAt;

  void _maybeSendTelemetry(AstralithState state, {bool force = false}) {
    if (!force && _didSendInitialTelemetry) return;
    _didSendInitialTelemetry = true;
    Future<void>.delayed(Duration(seconds: force ? 1 : 3), () async {
      if (!mounted) return;
      try {
        await ref.read(cloudSyncProvider.notifier).ensureInitialized();
      } catch (_) {}
      if (!mounted) return;
      final cur = ref.read(astralithProvider).valueOrNull ?? state;
      await TelemetryService.instance.sendHeartbeat(
        languageCode: cur.user.languageCode,
        primaryCurrency: cur.displayCurrency,
        isAuthenticated: cur.user.isAuthenticated,
        isDemoMode: cur.user.isDemoMode,
        force: force,
      );
      await ref.read(announcementsProvider.notifier).refresh();
    });
  }

  void _maybeAutoCheckUpdates(AstralithState state, {bool force = false}) {
    if (!state.user.isAuthenticated) return;
    if (!force && _didAutoCheckUpdates) return;
    final now = DateTime.now();
    if (force &&
        _lastUpdateCheckAt != null &&
        now.difference(_lastUpdateCheckAt!) < const Duration(hours: 2)) {
      return;
    }
    _didAutoCheckUpdates = true;
    _lastUpdateCheckAt = now;
    Future<void>.delayed(
      Duration(seconds: force ? 1 : 2),
      () async {
        if (!mounted) return;
        final res = await ref
            .read(appUpdateProvider.notifier)
            .checkForUpdates(languageCode: state.user.languageCode);
        if (!mounted) return;
        final dismissed = ref.read(appUpdateProvider).dismissedVersion;
        if (res.hasUpdate &&
            res.release != null &&
            res.release!.version != dismissed) {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            isDismissible: !res.release!.isMandatory,
            enableDrag: !res.release!.isMandatory,
            backgroundColor: Colors.transparent,
            builder: (_) => const AppUpdateSheet(),
          );
        }
      },
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: 1);
    _pageController.addListener(_onPageScroll);
    Future<void>.microtask(_loadWelcomeState);
    Future<void>.microtask(() => ref.read(autoTrackProvider.notifier).bootstrap());
  }

  Future<void> _loadWelcomeState() async {
    final seen = await WelcomeOnboardingStorage.hasSeen();
    if (!mounted) return;
    setState(() {
      _welcomeSeen = seen;
      _welcomeChecked = true;
    });
  }

  Future<void> _completeWelcome() async {
    await WelcomeOnboardingStorage.markSeen();
    if (!mounted) return;
    setState(() => _welcomeSeen = true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      ref.read(autoTrackProvider.notifier).refreshPermissionAndDrain();
      ref.read(otaPatchProvider.notifier).checkForPatch(autoDownload: true);
      final current = ref.read(astralithProvider).valueOrNull;
      if (current != null && current.user.isAuthenticated && !current.isLocked) {
        _maybeAutoCheckUpdates(current, force: true);
        _maybeSendTelemetry(current, force: true);
      }
    }
  }

  void _onPageScroll() {
    if (_pageController.hasClients && _pageController.page != null) {
      _pagePosition.value = _pageController.page!;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    _pagePosition.dispose();
    super.dispose();
  }

  Future<void> _animateToPage(int index) async {
    ref.read(astralithProvider.notifier).setActiveTab(index);
    if (!_pageController.hasClients) return;
    _isAnimatingToPage = true;
    try {
      await _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.fastOutSlowIn,
      );
    } finally {
      _isAnimatingToPage = false;
    }
  }

  void _handleBackNavigation(AstralithState state) {
    if (state.activeTabIndex != 1) {
      AstralithHaptics.light();
      _animateToPage(1);
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      AstralithHaptics.light();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              state.strings.pressBackAgainToExit,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AstralithColors.pureWhite,
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xEE232327),
            margin: const EdgeInsets.fromLTRB(44, 0, 44, 92),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withOpacity(0.14)),
            ),
          ),
        );
      return;
    }

    SystemNavigator.pop();
  }

  void _openQuickRecordDirectly(AstralithState state) {
    if (state.cards.isEmpty) {
      _animateToPage(2);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.55),
      builder: (_) => const SendRequestSheet(
        initialMode: TransferMode.cashExpense,
      ),
    );
  }

  void _showQuickActionHub(AstralithState state) {
    final p = AstralithPalette.of(context);
    final isId = state.user.languageCode == 'id';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.52),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: p.borderStrong),
              boxShadow: p.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.borderStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  isId ? 'Aksi Cepat' : 'Quick Actions',
                  style: TextStyle(
                    color: p.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _QuickHubTile(
                        title: isId ? 'Catat' : 'Log',
                        subtitle: isId ? 'Keluar / Masuk' : 'Expense / Income',
                        icon: AwesomeIcon.edit,
                        color: const Color(0xFF22C55E),
                        palette: p,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          _openQuickRecordDirectly(state);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickHubTile(
                        title: isId ? 'Transfer' : 'Transfer',
                        subtitle: isId ? 'Antar dompet' : 'Send / Move',
                        icon: AwesomeIcon.swap,
                        color: const Color(0xFF3B82F6),
                        palette: p,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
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
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _QuickHubTile(
                        title: 'Astra AI',
                        subtitle: isId ? 'Chat & auto-catat' : 'Chat & smart log',
                        icon: AwesomeIcon.sparkle,
                        color: const Color(0xFFA855F7),
                        palette: p,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          Navigator.of(context).push(
                            AstralithPageRoute(
                              builder: (_) => const AstraAiScreen(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _QuickHubTile(
                        title: isId ? 'Scan Struk' : 'Scan Receipt',
                        subtitle: isId ? 'OCR otomatis' : 'Offline OCR',
                        icon: AwesomeIcon.receipt,
                        color: const Color(0xFFF59E0B),
                        palette: p,
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          showModalBottomSheet<void>(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => const ReceiptScannerSheet(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _QuickHubWideTile(
                  title: isId ? 'Patungan / Split Bill' : 'Split Bill',
                  subtitle: isId
                      ? 'Bagi tagihan bareng teman & share WA'
                      : 'Split expenses & share summary',
                  icon: AwesomeIcon.splitBill,
                  color: const Color(0xFFEC4899),
                  palette: p,
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    Navigator.of(context).push(
                      AstralithPageRoute(
                        builder: (_) => const SplitBillScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(astralithProvider);
    final p = AstralithPalette.of(context);

    return asyncState.when(
      // Minimal obsidian emblem while local DB initializes (<300ms)
      loading: () => const _MinimalBootScreen(),
      error: (err, _) => Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Failed to initialize Astralith:\n$err',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AstralithColors.pureWhite),
            ),
          ),
        ),
      ),
      data: (state) {
        _maybeSendTelemetry(state);
        if (state.user.isAuthenticated && !state.isLocked) {
          _maybeAutoCheckUpdates(state);
        }
        ref.listen<OtaPatchState>(otaPatchProvider, (prev, next) {
          if (prev?.stage != OtaPatchStage.restartRequired &&
              next.stage == OtaPatchStage.restartRequired &&
              mounted) {
            final isId = state.user.languageCode == 'id';
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: AstralithColors.mintEmeraldDeep,
                  duration: const Duration(seconds: 6),
                  content: Text(
                    isId
                        ? 'Update ringan siap! Buka ulang Astralith untuk fitur terbaru.'
                        : 'Instant patch ready! Reopen Astralith for new features.',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  action: SnackBarAction(
                    label: isId ? 'Terapkan' : 'Apply',
                    textColor: Colors.white,
                    onPressed: () => SystemNavigator.pop(),
                  ),
                ),
              );
          }
        });
        ref.listen<AutoTrackState>(autoTrackProvider, (prev, next) {
          if (prev != null &&
              next.autoSavedCount > prev.autoSavedCount &&
              next.lastAutoSavedTitle != null &&
              mounted) {
            final isId = state.user.languageCode == 'id';
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: AstralithColors.vibrantGreen,
                  duration: const Duration(seconds: 3),
                  content: Text(
                    isId
                        ? 'Auto-Catat: ${next.lastAutoSavedTitle}'
                        : 'Auto-Logged: ${next.lastAutoSavedTitle}',
                    style: const TextStyle(
                      color: AstralithColors.obsidianBg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              );
          }
        });
        final syncSnap = ref.watch(cloudSyncProvider);
        final Widget activeScreen;
        if (syncSnap.isPasswordRecoveryPending) {
          activeScreen = const ResetPasswordScreen(
            key: ValueKey('reset_password_screen'),
          );
        } else if (!state.user.isAuthenticated) {
          if (!_welcomeChecked) {
            activeScreen = const _MinimalBootScreen();
          } else if (!_welcomeSeen) {
            activeScreen = WelcomeOnboardingScreen(
              key: const ValueKey('welcome_onboarding_screen'),
              isId: state.user.languageCode == 'id',
              onFinish: _completeWelcome,
            );
          } else {
            activeScreen = LoginScreen(
              key: const ValueKey('login_screen'),
              onReplayWelcome: () => setState(() => _welcomeSeen = false),
            );
          }
        } else if (state.isLocked && state.user.hasPin) {
          activeScreen = const PinLockScreen(
            key: ValueKey('pin_lock_screen'),
            mode: PinLockMode.unlock,
          );
        } else {
          // Ensure floating dock position syncs with activeTabIndex when remounting after auth
          if (!_pageController.hasClients &&
              _pagePosition.value != state.activeTabIndex.toDouble()) {
            _pagePosition.value = state.activeTabIndex.toDouble();
          }
          activeScreen = PopScope(
            key: const ValueKey('main_shell'),
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) {
                _handleBackNavigation(state);
              }
            },
            child: Scaffold(
              backgroundColor: p.bg,
              body: Stack(
                children: [
                  PageView(
                    controller: _pageController,
                    allowImplicitScrolling: true,
                    physics: const ClampingScrollPhysics(),
                    onPageChanged: (index) {
                      if (!_isAnimatingToPage) {
                        ref
                            .read(astralithProvider.notifier)
                            .setActiveTab(index);
                      }
                    },
                    children: [
                      const _KeepAliveTab(
                        child: InsightsScreen(),
                      ),
                      _KeepAliveTab(
                        child: HomeScreen(
                          onNavigateToCards: () => _animateToPage(2),
                          onNavigateToInsights: () => _animateToPage(0),
                        ),
                      ),
                      const _KeepAliveTab(
                        child: CardsScreen(),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Builder(
                      builder: (dockCtx) {
                        final keyboardOpen =
                            MediaQuery.viewInsetsOf(dockCtx).bottom > 80;
                        return IgnorePointer(
                          ignoring: keyboardOpen,
                          child: AnimatedSlide(
                            offset: keyboardOpen
                                ? const Offset(0, 1.4)
                                : Offset.zero,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            child: AnimatedOpacity(
                              opacity: keyboardOpen ? 0.0 : 1.0,
                              duration: const Duration(milliseconds: 160),
                              child: ValueListenableBuilder<double>(
                                valueListenable: _pagePosition,
                                builder: (_, pos, __) => FloatingPillDock(
                                  activeIndex: state.activeTabIndex,
                                  pagePosition: pos,
                                  onSelect: _animateToPage,
                                  onQuickAction: () {
                                    Navigator.of(context).push(
                                      AstralithPageRoute(
                                        builder: (_) => const AstraAiScreen(),
                                      ),
                                    );
                                  },
                                  onQuickActionLongPress: () =>
                                      _showQuickActionHub(state),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: activeScreen,
        );
      },
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RepaintBoundary(child: widget.child);
  }
}

class _MinimalBootScreen extends StatelessWidget {
  const _MinimalBootScreen();

  @override
  Widget build(BuildContext context) {
    final p = AstralithPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: Center(
        child: Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black,
            border: Border.all(
              color: Colors.white.withOpacity(0.18),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withOpacity(0.08),
                blurRadius: 32,
                spreadRadius: 2,
              ),
            ],
          ),
          padding: const EdgeInsets.all(6),
          child: ClipOval(
            child: Image.asset(
              'assets/images/astralith_logo.jpg',
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickHubTile extends StatelessWidget {
  const _QuickHubTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.palette,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final AwesomeIcon icon;
  final Color color;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          AstralithHaptics.light();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withOpacity(palette.isDark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(icon, size: 18, color: color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.inkSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickHubWideTile extends StatelessWidget {
  const _QuickHubWideTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.palette,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final AwesomeIcon icon;
  final Color color;
  final AstralithPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          AstralithHaptics.light();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withOpacity(palette.isDark ? 0.18 : 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: AstralithIcon(icon, size: 17, color: color),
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
                        color: palette.ink,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.inkSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              AstralithIcon(
                AwesomeIcon.arrowRight,
                size: 16,
                color: palette.inkSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
