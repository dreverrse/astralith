package com.astralith.astralith

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class AstralithHomeWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.astralith_home_widget).apply {
                val balance = widgetData.getString("astralith_total_balance", "$ 7,854.43") ?: "$ 7,854.43"
                val spending = widgetData.getString("astralith_monthly_spending", "$ 1,385") ?: "$ 1,385"
                val updated = widgetData.getString("astralith_updated_at", "--:--") ?: "--:--"

                setTextViewText(R.id.widget_total_balance, balance)
                setTextViewText(R.id.widget_monthly_spending, "Spending: $spending")
                setTextViewText(R.id.widget_updated_at, updated)

                val quickSendPending = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("astralith://quick-send")
                )
                setOnClickPendingIntent(R.id.widget_btn_send, quickSendPending)

                val quickCashPending = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("astralith://quick-cash")
                )
                setOnClickPendingIntent(R.id.widget_btn_cash, quickCashPending)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
