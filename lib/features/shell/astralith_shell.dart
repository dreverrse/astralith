import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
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

/// Main Gesture-First App Shell with continuous swipe parallax & smooth Auth/Lock switcher
class AstralithShell extends ConsumerStatefulWidget {
  const AstralithShell({super.key});

  @override
  ConsumerState<AstralithShell> createState() => _AstralithShellState();
}

class _AstralithShellState extends ConsumerState<AstralithShell> {
  late final PageController _pageController;
  final ValueNotifier<double> _pagePosition = ValueNotifier<double>(1.0);
  StreamSubscription<Uri?>? _widgetClickSub;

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

  void _animateToPage(int index) {
    ref.read(astralithProvider.notifier).setActiveTab(index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutQuart,
      );
    }
  }

  Widget _buildParallaxPage(int index, Widget child) {
    return ValueListenableBuilder<double>(
      valueListenable: _pagePosition,
      builder: (_, pos, c) {
        final dist = (pos - index).abs().clamp(0.0, 1.0);
        final scale = 1.0 - (dist * 0.04);
        final opacity = 1.0 - (dist * 0.22);
        return Transform.scale(
          scale: scale,
          child: Opacity(opacity: opacity, child: c),
        );
      },
      child: child,
    );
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
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_pageController.hasClients) {
              final currentPage = _pageController.page?.round() ?? 1;
              if (currentPage != state.activeTabIndex) {
                _pageController.animateToPage(
                  state.activeTabIndex,
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutQuart,
                );
              }
            }
          });

          activeScreen = Scaffold(
            key: const ValueKey('main_shell'),
            backgroundColor: AstralithColors.obsidianBg,
            body: Stack(
              children: [
                PageView(
                  controller: _pageController,
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  onPageChanged: (index) {
                    ref.read(astralithProvider.notifier).setActiveTab(index);
                  },
                  children: [
                    _buildParallaxPage(0, const InsightsScreen()),
                    _buildParallaxPage(
                      1,
                      HomeScreen(
                        onNavigateToCards: () => _animateToPage(2),
                        onNavigateToInsights: () => _animateToPage(0),
                      ),
                    ),
                    _buildParallaxPage(2, const CardsScreen()),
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
          );
        }

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutQuart,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(animation),
              child: child,
            ),
          ),
          child: activeScreen,
        );
      },
    );
  }
}
