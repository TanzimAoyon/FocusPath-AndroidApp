package com.example.focuspath_android_app.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import es.antonborri.home_widget.HomeWidgetProvider

class FocusStreakSmallWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val views = FocusWidgetRenderer.buildSmallViews(context, widgetData)
        appWidgetIds.forEach { appWidgetId ->
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
        FocusWidgetRenderer.scheduleNextMoodRefresh(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        FocusWidgetRenderer.scheduleNextMoodRefresh(context)
    }
}
