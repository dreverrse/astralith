import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/astralith_colors.dart';
import '../../state/astralith_providers.dart';
import '../cards/cards_screen.dart';
import '../home/home_screen.dart';
import '../insights/insights_screen.dart';
import '../recipients/recipients_screen.dart';
import '../security/pin_lock_screen.dart';
import '../transfer/send_request_sheet.dart';
import 'widgets/floating_pill_dock.dart';

/// Main Gesture-First App Shell (PRD Sections 4.1 & 4.2)
/// Supports natural horizontal swipe between Insights (0) <-> Home (1) <-> Cards (2)
/// with spring physics and Floating Bottom Pill Dock.
class AstralithShell extends ConsumerStatefulWidget {
  const AstralithShell({super.key});

  @override
  ConsumerState<AstralithShell> createState() => _AstralithShellState();
}

class _AstralithShellState extends ConsumerState<AstralithShell> {
  late final PageController _pageController;
  StreamSubscription<Uri?>? _widgetClickSub;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 1);
    _setupHomeWidgetDeepLinks();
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
    if (state == null || (state.isLocked && state.user.hasPin)) return;

    final host = uri.host.toLowerCase();
    if (host == 'quick-send') {
      Navigator.of(context).push(
        MaterialPageRoute(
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
    _pageController.dispose();
    super.dispose();
  }

  void _animateToPage(int index) {
    ref.read(astralithProvider.notifier).setActiveTab(index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutBack,
      );
    }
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
        if (state.isLocked && state.user.hasPin) {
          return const PinLockScreen(mode: PinLockMode.unlock);
        }

        // Sync PageController if state tab changed externally
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_pageController.hasClients) {
            final currentPage = _pageController.page?.round() ?? 1;
            if (currentPage != state.activeTabIndex) {
              _pageController.animateToPage(
                state.activeTabIndex,
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
              );
            }
          }
        });

        return Scaffold(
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
                  const InsightsScreen(),
                  HomeScreen(
                    onNavigateToCards: () => _animateToPage(2),
                    onNavigateToInsights: () => _animateToPage(0),
                  ),
                  const CardsScreen(),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: FloatingPillDock(
                  activeIndex: state.activeTabIndex,
                  onSelect: _animateToPage,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
