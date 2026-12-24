package com.example.focuspath_android_app.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class FocusWidgetMoodRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        FocusWidgetRenderer.updateAllWidgets(context)
    }
}
