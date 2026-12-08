import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../services/telemetry_service.dart';
import '../../state/astralith_providers.dart';
import '../auth/login_screen.dart';
import '../cards/cards_screen.dart';
import '../home/home_screen.dart';
import '../insights/insights_screen.dart';
import '../onboarding/app_tutorial_overlay.dart';
import '../security/pin_lock_screen.dart';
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
  bool _didCheckTutorial = false;
  bool _showTutorial = false;
  final TutorialTargets _tutorialTargets = TutorialTargets();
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

  void _maybeShowFirstTimeTutorial(AstralithState state) {
    if (!state.user.isAuthenticated || state.isLocked || _didCheckTutorial) {
      return;
    }
    _didCheckTutorial = true;
    AppTutorialStorage.hasSeen().then((seen) {
      if (seen || !mounted) return;
      Future<void>.delayed(const Duration(milliseconds: 480), () {
        if (!mounted) return;
        final current = ref.read(astralithProvider).valueOrNull;
        if (current == null ||
            !current.user.isAuthenticated ||
            current.isLocked) {
          return;
        }
        setState(() => _showTutorial = true);
      });
    });
  }

  void _replayTutorial() {
    if (!mounted) return;
    setState(() => _showTutorial = true);
  }

  void _completeTutorial() {
    if (!mounted) return;
    setState(() => _showTutorial = false);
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
        if (!mounted || _showTutorial) return;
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
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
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
    if (_showTutorial) {
      AstralithHaptics.light();
      AppTutorialStorage.markSeen();
      setState(() => _showTutorial = false);
      return;
    }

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

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(astralithProvider);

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
          _maybeShowFirstTimeTutorial(state);
          _maybeAutoCheckUpdates(state);
        }
        final Widget activeScreen;
        if (!state.user.isAuthenticated) {
          activeScreen = const LoginScreen(key: ValueKey('login_screen'));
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
              backgroundColor: AstralithColors.obsidianBg,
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
                      _KeepAliveTab(
                        child: InsightsScreen(
                          toolsKey: _tutorialTargets.insightsToolsKey,
                        ),
                      ),
                      _KeepAliveTab(
                        child: HomeScreen(
                          onNavigateToCards: () => _animateToPage(2),
                          onNavigateToInsights: () => _animateToPage(0),
                          onReplayTutorial: _replayTutorial,
                          profileKey: _tutorialTargets.homeProfileKey,
                          scanKey: _tutorialTargets.homeScanKey,
                          quickActionsKey:
                              _tutorialTargets.homeQuickActionsKey,
                          transactionsHeaderKey:
                              _tutorialTargets.homeTransactionsKey,
                        ),
                      ),
                      _KeepAliveTab(
                        child: CardsScreen(
                          addCardKey: _tutorialTargets.cardsAddKey,
                          nfcVaultKey: _tutorialTargets.cardsNfcVaultKey,
                          glassWalletKey: _tutorialTargets.cardsDeckKey,
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _pagePosition,
                      builder: (_, pos, __) => FloatingPillDock(
                        activeIndex: state.activeTabIndex,
                        pagePosition: pos,
                        onSelect: _animateToPage,
                        insightsTabKey: _tutorialTargets.dockInsightsKey,
                        cardsTabKey: _tutorialTargets.dockCardsKey,
                      ),
                    ),
                  ),
                  if (_showTutorial)
                    Positioned.fill(
                      child: AppTutorialOverlay(
                        languageCode: state.user.languageCode,
                        targets: _tutorialTargets,
                        onSwitchTab: _animateToPage,
                        onFinish: _completeTutorial,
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
    return Scaffold(
      backgroundColor: const Color(0xFF050507),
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
