import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../core/utils/haptics.dart';
import '../../core/widgets/astralith_page_route.dart';
import '../../state/astralith_providers.dart';
import '../auth/login_screen.dart';
import '../cards/cards_screen.dart';
import '../home/home_screen.dart';
import '../insights/insights_screen.dart';
import '../recipients/recipients_screen.dart';
import '../security/pin_lock_screen.dart';
import '../transfer/send_request_sheet.dart';
import 'widgets/floating_pill_dock.dart';

/// Ultra-smooth 60/120 FPS Gesture-First App Shell with Smart Android Back Handling (v1.4.0)
/// - Back on Insights/Cards returns smoothly to Home instead of closing the app.
/// - Back on Home requires double-back within 2 seconds to exit.
class AstralithShell extends ConsumerStatefulWidget {
  const AstralithShell({super.key});

  @override
  ConsumerState<AstralithShell> createState() => _AstralithShellState();
}

class _AstralithShellState extends ConsumerState<AstralithShell> {
  late final PageController _pageController;
  final ValueNotifier<double> _pagePosition = ValueNotifier<double>(1.0);
  StreamSubscription<Uri?>? _widgetClickSub;
  bool _isAnimatingToPage = false;
  DateTime? _lastBackPressedAt;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 1);
    _pageController.addListener(_onPageScroll);
    _setupHomeWidgetDeepLinks();
  }

  void _onPageScroll() {
    if (_pageController.hasClients && _pageController.page != null) {
      _pagePosition.value = _pageController.page!;
    }
  }

  Future<void> _setupHomeWidgetDeepLinks() async {
    final widgetService = ref.read(homeWidgetServiceProvider);
    final initialUri = await widgetService.getInitialLaunchUri();
    if (initialUri != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _handleWidgetUri(initialUri);
      });
    }
    _widgetClickSub = widgetService.widgetClicks.listen((uri) {
      if (uri != null && mounted) {
        _handleWidgetUri(uri);
      }
    });
  }

  void _handleWidgetUri(Uri uri) {
    final state = ref.read(astralithProvider).valueOrNull;
    if (state == null ||
        !state.user.isAuthenticated ||
        (state.isLocked && state.user.hasPin)) {
      return;
    }

    final host = uri.host.toLowerCase();
    if (host == 'quick-send') {
      Navigator.of(context).push(
        AstralithPageRoute(
          builder: (_) => const RecipientsScreen(initialMode: TransferMode.send),
        ),
      );
    } else if (host == 'quick-cash') {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withOpacity(0.55),
        builder: (_) => const SendRequestSheet(
          initialMode: TransferMode.cashExpense,
        ),
      );
    } else if (host == 'open-cards') {
      _animateToPage(2);
    }
  }

  @override
  void dispose() {
    _widgetClickSub?.cancel();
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
    // 1. If on Insights (0) or Cards (2), smoothly return to Home (1)
    if (state.activeTabIndex != 1) {
      AstralithHaptics.light();
      _animateToPage(1);
      return;
    }

    // 2. If already on Home (1), require double-back within 2 seconds to exit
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
      loading: () => const Scaffold(
        backgroundColor: AstralithColors.obsidianBg,
        body: Center(
          child: CircularProgressIndicator(color: AstralithColors.solarYellow),
        ),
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
        final Widget activeScreen;
        if (!state.user.isAuthenticated) {
          activeScreen = const LoginScreen(key: ValueKey('login_screen'));
        } else if (state.isLocked && state.user.hasPin) {
          activeScreen = const PinLockScreen(
            key: ValueKey('pin_lock_screen'),
            mode: PinLockMode.unlock,
          );
        } else {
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

/// Keeps each PageView tab mounted in memory so switching tabs is instantaneous.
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
