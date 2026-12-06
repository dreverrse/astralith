import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../state/astralith_providers.dart';
import '../auth/login_screen.dart';
import '../cards/cards_screen.dart';
import '../home/home_screen.dart';
import '../insights/insights_screen.dart';
import '../security/pin_lock_screen.dart';
import '../update/app_update_sheet.dart';
import '../welcome/welcome_screen.dart';
import 'widgets/floating_pill_dock.dart';

/// Ultra-smooth 60/120 FPS Gesture-First App Shell (v1.6.0):
/// - Shows branded WelcomeScreen during initial boot & first-time onboarding (no cold spinner).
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
  bool _dismissedWelcome = false;
  bool _didAutoCheckUpdates = false;
  DateTime? _lastUpdateCheckAt;
  DateTime? _lastBackPressedAt;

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
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      final current = ref.read(astralithProvider).valueOrNull;
      if (current != null && current.user.isAuthenticated && !current.isLocked) {
        _maybeAutoCheckUpdates(current, force: true);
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

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(astralithProvider);

    return asyncState.when(
      // Branded Welcome Page while local DB initializes (no cold loading spinner!)
      loading: () => const WelcomeScreen(
        key: ValueKey('welcome_boot'),
        isBooting: true,
      ),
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
        if (state.user.isAuthenticated && !state.isLocked) {
          _maybeAutoCheckUpdates(state);
        }
        final Widget activeScreen;
        if (!state.user.isAuthenticated) {
          if (!_dismissedWelcome) {
            activeScreen = WelcomeScreen(
              key: const ValueKey('welcome_ready'),
              isBooting: false,
              languageCode: state.user.languageCode,
              onGetStarted: () => setState(() => _dismissedWelcome = true),
              onToggleLanguage: () {
                final next = state.user.languageCode == 'id' ? 'en' : 'id';
                ref.read(astralithProvider.notifier).setLanguage(next);
              },
            );
          } else {
            activeScreen = PopScope(
              key: const ValueKey('login_screen_scope'),
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) {
                  AstralithHaptics.light();
                  setState(() => _dismissedWelcome = false);
                }
              },
              child: const LoginScreen(key: ValueKey('login_screen')),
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
                      const _KeepAliveTab(child: InsightsScreen()),
                      _KeepAliveTab(
                        child: HomeScreen(
                          onNavigateToCards: () => _animateToPage(2),
                          onNavigateToInsights: () => _animateToPage(0),
                        ),
                      ),
                      const _KeepAliveTab(child: CardsScreen()),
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
                      ),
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
