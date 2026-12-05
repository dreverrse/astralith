import 'dart:async';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import '../core/utils/currency_formatter.dart';
import '../state/astralith_providers.dart';

/// Home Screen Widget Bridge for Android AppWidget & iOS WidgetKit (PRD Phase 3)
class HomeWidgetService {
  static const String appGroupId = 'group.com.astralith.app';
  static const String androidWidgetName = 'AstralithHomeWidgetProvider';
  static const String iOSWidgetName = 'AstralithWidget';

  static const String kTotalBalance = 'astralith_total_balance';
  static const String kMonthlySpending = 'astralith_monthly_spending';
  static const String kTopCardLabel = 'astralith_top_card_label';
  static const String kTopCardBalance = 'astralith_top_card_balance';
  static const String kUpdatedAt = 'astralith_updated_at';

  Future<void> initialize() async {
    try {
      await HomeWidget.setAppGroupId(appGroupId);
    } catch (_) {
      // Safe no-op on unsupported platforms or unit tests
    }
  }

  /// Syncs live balance & monthly spending snapshot to native home widgets.
  Future<void> syncState(AstralithState state) async {
    try {
      final totalStr = CurrencyFormatter.formatInline(
        state.totalActiveBalance,
        currency: state.displayCurrency,
      );
      final spendStr = CurrencyFormatter.formatInline(
        state.currentMonthSpending,
        currency: state.displayCurrency,
      );

      final primaryCard = state.cards.isNotEmpty
          ? state.cards.firstWhere(
              (c) => c.isActive,
              orElse: () => state.cards.first,
            )
          : null;

      final cardBal = primaryCard != null
          ? CurrencyFormatter.formatInline(
              CurrencyFormatter.convert(
                amount: primaryCard.balance,
                fromCurrency: primaryCard.currency,
                toCurrency: state.displayCurrency,
              ),
              currency: state.displayCurrency,
            )
          : totalStr;

      await HomeWidget.saveWidgetData<String>(kTotalBalance, totalStr);
      await HomeWidget.saveWidgetData<String>(kMonthlySpending, spendStr);
      await HomeWidget.saveWidgetData<String>(
        kTopCardLabel,
        primaryCard != null
            ? '${primaryCard.label} · ${primaryCard.lastFour}'
            : 'Astralith',
      );
      await HomeWidget.saveWidgetData<String>(kTopCardBalance, cardBal);
      await HomeWidget.saveWidgetData<String>(
        kUpdatedAt,
        DateFormat('HH:mm').format(DateTime.now()),
      );

      await HomeWidget.updateWidget(
        androidName: androidWidgetName,
        iOSName: iOSWidgetName,
      );
    } catch (_) {
      // Ignore widget update failures on emulators without widget host
    }
  }

  /// Checks if the app was cold-started by tapping a Home Screen Widget action.
  Future<Uri?> getInitialLaunchUri() async {
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {
      return null;
    }
  }

  /// Stream of deep-link URIs when user taps Quick Send / Quick Cash on widget.
  Stream<Uri?> get widgetClicks => HomeWidget.widgetClicked;
}
