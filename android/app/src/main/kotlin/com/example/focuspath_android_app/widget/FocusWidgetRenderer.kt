package com.example.focuspath_android_app.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import com.example.focuspath_android_app.MainActivity
import com.example.focuspath_android_app.R
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

enum class FocusWidgetMood {
    HAPPY,
    HOPEFUL,
    STERN,
    URGENT,
    SAD,
}

data class FocusWidgetState(
    val streak: Int,
    val xp: Int,
    val completedToday: Boolean,
    val dailyProgressPct: Int,
    val weekDotsMask: Int,
    val partnerName: String,
    val sharedGoalTitle: String,
    val suggestedTitle: String,
    val suggestedMinutes: Int,
    val suggestedTaskId: String,
    val suggestedTaskType: String,
    val mood: FocusWidgetMood,
    val caption: String,
    val shortStatus: String,
)

object FocusWidgetRenderer {
    const val ACTION_MOOD_REFRESH = "com.example.focuspath_android_app.ACTION_WIDGET_MOOD_REFRESH"
    private const val MOOD_ALARM_REQUEST_CODE = 44081

    private const val KEY_STREAK = "fp_streak"
    private const val KEY_XP = "fp_xp"
    private const val KEY_COMPLETED_TODAY = "fp_completed_today"
    private const val KEY_SNAPSHOT_DATE = "fp_snapshot_date"
    private const val KEY_DAILY_PROGRESS_PCT = "fp_daily_progress_pct"
    private const val KEY_WEEK_DOTS_MASK = "fp_week_dots_mask"
    private const val KEY_PARTNER_NAME = "fp_partner_name"
    private const val KEY_SHARED_GOAL_TITLE = "fp_shared_goal_title"
    private const val KEY_SUGGESTED_TITLE = "fp_suggested_title"
    private const val KEY_SUGGESTED_MINUTES = "fp_suggested_minutes"
    private const val KEY_SUGGESTED_TASK_ID = "fp_suggested_task_id"
    private const val KEY_SUGGESTED_TASK_TYPE = "fp_suggested_task_type"

    private val dotIds = intArrayOf(
        R.id.widget_dot_0,
        R.id.widget_dot_1,
        R.id.widget_dot_2,
        R.id.widget_dot_3,
        R.id.widget_dot_4,
        R.id.widget_dot_5,
        R.id.widget_dot_6,
    )

    private val dayLabelIds = intArrayOf(
        R.id.widget_day_0,
        R.id.widget_day_1,
        R.id.widget_day_2,
        R.id.widget_day_3,
        R.id.widget_day_4,
        R.id.widget_day_5,
        R.id.widget_day_6,
    )

    fun readState(
        prefs: SharedPreferences,
        now: Calendar = Calendar.getInstance(),
    ): FocusWidgetState {
        val streak = readInt(prefs, KEY_STREAK, 0).coerceAtLeast(0)
        val xp = readInt(prefs, KEY_XP, 0).coerceAtLeast(0)
        val snapshotDate = prefs.getString(KEY_SNAPSHOT_DATE, "") ?: ""
        val todayDate = formatDateKey(now)
        val isSameDaySnapshot = snapshotDate.isEmpty() || snapshotDate == todayDate
        val completedToday = isSameDaySnapshot && prefs.getBoolean(KEY_COMPLETED_TODAY, false)
        val dailyProgressPct = if (isSameDaySnapshot) {
            readInt(prefs, KEY_DAILY_PROGRESS_PCT, 0).coerceIn(0, 100)
        } else {
            0
        }
        val weekDotsMask = readInt(prefs, KEY_WEEK_DOTS_MASK, 0)
        val partnerName = (prefs.getString(KEY_PARTNER_NAME, "") ?: "").trim()
        val sharedGoalTitle = (prefs.getString(KEY_SHARED_GOAL_TITLE, "") ?: "").trim()
        val suggestedTitle = (prefs.getString(KEY_SUGGESTED_TITLE, "") ?: "").trim()
            .ifEmpty { "Deep Focus Sprint" }
        val suggestedMinutes = readInt(prefs, KEY_SUGGESTED_MINUTES, 25).coerceIn(5, 180)
        val suggestedTaskId = (prefs.getString(KEY_SUGGESTED_TASK_ID, "") ?: "").trim()
        val suggestedTaskType = (prefs.getString(KEY_SUGGESTED_TASK_TYPE, "") ?: "").trim()

        val hour = now.get(Calendar.HOUR_OF_DAY)
        val mood = resolveMood(
            completedToday = completedToday,
            streak = streak,
            hourOfDay = hour,
        )
        val caption = resolveCaption(
            mood = mood,
            streak = streak,
            partnerName = partnerName,
        )
        val shortStatus = resolveShortStatus(
            mood = mood,
            streak = streak,
            partnerName = partnerName,
        )

        return FocusWidgetState(
            streak = streak,
            xp = xp,
            completedToday = completedToday,
            dailyProgressPct = dailyProgressPct,
            weekDotsMask = weekDotsMask,
            partnerName = partnerName,
            sharedGoalTitle = sharedGoalTitle,
            suggestedTitle = suggestedTitle,
            suggestedMinutes = suggestedMinutes,
            suggestedTaskId = suggestedTaskId,
            suggestedTaskType = suggestedTaskType,
            mood = mood,
            caption = caption,
            shortStatus = shortStatus,
        )
    }

    fun resolveMood(
        completedToday: Boolean,
        streak: Int,
        hourOfDay: Int,
    ): FocusWidgetMood {
        if (completedToday) return FocusWidgetMood.HAPPY
        if (streak <= 0) return FocusWidgetMood.SAD
        if (hourOfDay >= 22) return FocusWidgetMood.URGENT
        if (hourOfDay >= 18) return FocusWidgetMood.STERN
        return FocusWidgetMood.HOPEFUL
    }

    private fun resolveCaption(
        mood: FocusWidgetMood,
        streak: Int,
        partnerName: String,
    ): String {
        if (mood == FocusWidgetMood.HAPPY) {
            return if (streak > 0) "Focus locked in! Streak safe!" else "Focus locked in!"
        }
        if (partnerName.isNotEmpty()) {
            return if (mood == FocusWidgetMood.URGENT) {
                "Last chance! Don't let $partnerName down!"
            } else {
                "Don't let $partnerName down!"
            }
        }
        return when (mood) {
            FocusWidgetMood.HAPPY -> "Streak safe!"
            FocusWidgetMood.HOPEFUL -> "Ready to focus?"
            FocusWidgetMood.STERN -> "Don't lose your $streak-day streak!"
            FocusWidgetMood.URGENT -> "Last chance! Save your $streak-day streak!"
            FocusWidgetMood.SAD -> "Tap to spark your streak!"
        }
    }

    private fun resolveShortStatus(
        mood: FocusWidgetMood,
        streak: Int,
        partnerName: String,
    ): String {
        if (mood == FocusWidgetMood.HAPPY) return "Streak safe!"
        if (mood == FocusWidgetMood.URGENT) return "Last chance!"
        if (partnerName.isNotEmpty()) return "Team $partnerName"
        return when (mood) {
            FocusWidgetMood.HAPPY -> "Streak safe!"
            FocusWidgetMood.HOPEFUL -> "Ready to focus?"
            FocusWidgetMood.STERN -> "Save ${streak}d!"
            FocusWidgetMood.URGENT -> "Last chance!"
            FocusWidgetMood.SAD -> "Spark streak!"
        }
    }

    private fun mascotDrawableFor(mood: FocusWidgetMood): Int = when (mood) {
        FocusWidgetMood.HAPPY -> R.drawable.ic_dragonfly_happy
        FocusWidgetMood.HOPEFUL -> R.drawable.ic_dragonfly_hopeful
        FocusWidgetMood.STERN -> R.drawable.ic_dragonfly_stern
        FocusWidgetMood.URGENT -> R.drawable.ic_dragonfly_urgent
        FocusWidgetMood.SAD -> R.drawable.ic_dragonfly_sad
    }

    private fun cardBackgroundFor(mood: FocusWidgetMood): Int = when (mood) {
        FocusWidgetMood.HAPPY -> R.drawable.widget_card_done_bg
        FocusWidgetMood.URGENT -> R.drawable.widget_card_urgent_bg
        else -> R.drawable.widget_card_bg
    }

    private fun isNightMode(context: Context): Boolean {
        val uiMode = context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
        return uiMode == Configuration.UI_MODE_NIGHT_YES
    }

    fun buildSmallViews(context: Context, prefs: SharedPreferences): RemoteViews {
        val state = readState(prefs)
        val views = RemoteViews(context.packageName, R.layout.widget_focus_streak_small)
        val night = isNightMode(context)
        val isUrgent = state.mood == FocusWidgetMood.URGENT

        views.setInt(R.id.widget_root, "setBackgroundResource", cardBackgroundFor(state.mood))
        views.setImageViewResource(R.id.widget_mascot, mascotDrawableFor(state.mood))
        views.setTextViewText(R.id.widget_streak_count, "${state.streak}d")
        views.setTextViewText(R.id.widget_status_short, state.shortStatus)

        val statusColor = when {
            isUrgent -> Color.parseColor("#FEF3C7")
            night -> Color.parseColor("#B6CEBF")
            else -> Color.parseColor("#3A5947")
        }
        views.setTextColor(R.id.widget_status_short, statusColor)

        val openIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("focuspath://home"),
        )
        views.setOnClickPendingIntent(R.id.widget_root, openIntent)
        return views
    }

    fun buildMediumViews(context: Context, prefs: SharedPreferences): RemoteViews {
        val state = readState(prefs)
        val views = RemoteViews(context.packageName, R.layout.widget_daily_companion_medium)
        val night = isNightMode(context)
        val isUrgent = state.mood == FocusWidgetMood.URGENT

        views.setInt(R.id.widget_root, "setBackgroundResource", cardBackgroundFor(state.mood))
        views.setImageViewResource(R.id.widget_mascot, mascotDrawableFor(state.mood))
        views.setTextViewText(
            R.id.widget_brand_label,
            if (state.partnerName.isNotEmpty() && !state.completedToday) {
                "Shared Goal"
            } else {
                "FocusPath"
            },
        )
        views.setTextViewText(R.id.widget_streak_count, "${state.streak}d streak")
        views.setTextViewText(R.id.widget_caption, state.caption)
        views.setProgressBar(R.id.widget_progress_bar, 100, state.dailyProgressPct, false)
        views.setTextViewText(R.id.widget_progress_label, "${state.dailyProgressPct}%")

        val brandColor = when {
            isUrgent -> Color.parseColor("#FDE68A")
            night -> Color.parseColor("#6EE7B7")
            else -> Color.parseColor("#1F7A4C")
        }
        val captionColor = when {
            isUrgent -> Color.parseColor("#FFFDF9")
            night -> Color.parseColor("#F3F7F2")
            else -> Color.parseColor("#132B1E")
        }
        val secondaryColor = when {
            isUrgent -> Color.parseColor("#FDE68A")
            night -> Color.parseColor("#A7C0B0")
            else -> Color.parseColor("#4E6B59")
        }
        views.setTextColor(R.id.widget_brand_label, brandColor)
        views.setTextColor(R.id.widget_caption, captionColor)
        views.setTextColor(R.id.widget_progress_label, secondaryColor)

        val openIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("focuspath://home"),
        )
        views.setOnClickPendingIntent(R.id.widget_root, openIntent)
        return views
    }

    fun buildLargeViews(context: Context, prefs: SharedPreferences): RemoteViews {
        val state = readState(prefs)
        val views = RemoteViews(context.packageName, R.layout.widget_focus_dashboard_large)
        val night = isNightMode(context)
        val isUrgent = state.mood == FocusWidgetMood.URGENT

        views.setInt(R.id.widget_root, "setBackgroundResource", cardBackgroundFor(state.mood))
        views.setImageViewResource(R.id.widget_mascot, mascotDrawableFor(state.mood))
        views.setTextViewText(R.id.widget_streak_count, "${state.streak}d")
        views.setTextViewText(R.id.widget_xp_count, "${state.xp} XP")
        views.setTextViewText(R.id.widget_caption, state.caption)
        views.setProgressBar(R.id.widget_progress_bar, 100, state.dailyProgressPct, false)
        views.setTextViewText(R.id.widget_progress_label, "${state.dailyProgressPct}% today")
        views.setTextViewText(
            R.id.widget_task_title,
            "${state.suggestedTitle} · ${state.suggestedMinutes}m",
        )

        val captionColor = when {
            isUrgent -> Color.parseColor("#FFFDF9")
            night -> Color.parseColor("#F3F7F2")
            else -> Color.parseColor("#132B1E")
        }
        val secondaryColor = when {
            isUrgent -> Color.parseColor("#FDE68A")
            night -> Color.parseColor("#A7C0B0")
            else -> Color.parseColor("#4E6B59")
        }
        views.setTextColor(R.id.widget_caption, captionColor)
        views.setTextColor(R.id.widget_progress_label, secondaryColor)
        views.setTextColor(R.id.widget_task_eyebrow, secondaryColor)
        views.setTextColor(R.id.widget_task_title, captionColor)

        for (i in 0 until 7) {
            val active = (state.weekDotsMask and (1 shl i)) != 0
            views.setImageViewResource(
                dotIds[i],
                if (active) R.drawable.widget_dot_active else R.drawable.widget_dot_idle,
            )
            views.setTextColor(dayLabelIds[i], secondaryColor)
        }

        views.setInt(
            R.id.widget_task_box,
            "setBackgroundResource",
            if (isUrgent) R.drawable.widget_task_box_urgent_bg else R.drawable.widget_task_box_bg,
        )
        views.setInt(
            R.id.widget_start_focus_btn,
            "setBackgroundResource",
            if (isUrgent) R.drawable.widget_button_focus_urgent else R.drawable.widget_button_focus,
        )
        views.setTextColor(
            R.id.widget_start_focus_btn,
            if (isUrgent) Color.parseColor("#991B1B") else Color.parseColor("#FFFFFF"),
        )

        val openHomeIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("focuspath://home"),
        )
        views.setOnClickPendingIntent(R.id.widget_root, openHomeIntent)

        val focusUri = Uri.Builder()
            .scheme("focuspath")
            .authority("focus")
            .appendQueryParameter("title", state.suggestedTitle)
            .appendQueryParameter("minutes", state.suggestedMinutes.toString())
            .apply {
                if (state.suggestedTaskId.isNotEmpty()) {
                    appendQueryParameter("taskId", state.suggestedTaskId)
                }
                if (state.suggestedTaskType.isNotEmpty()) {
                    appendQueryParameter("taskType", state.suggestedTaskType)
                }
            }
            .build()
        val startFocusIntent = HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            focusUri,
        )
        views.setOnClickPendingIntent(R.id.widget_start_focus_btn, startFocusIntent)
        views.setOnClickPendingIntent(R.id.widget_task_box, startFocusIntent)

        return views
    }

    fun updateAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val prefs = HomeWidgetPlugin.getData(context)

        val smallIds = manager.getAppWidgetIds(
            ComponentName(context, FocusStreakSmallWidgetProvider::class.java),
        )
        if (smallIds.isNotEmpty()) {
            val views = buildSmallViews(context, prefs)
            smallIds.forEach { id -> manager.updateAppWidget(id, views) }
        }

        val mediumIds = manager.getAppWidgetIds(
            ComponentName(context, DailyCompanionMediumWidgetProvider::class.java),
        )
        if (mediumIds.isNotEmpty()) {
            val views = buildMediumViews(context, prefs)
            mediumIds.forEach { id -> manager.updateAppWidget(id, views) }
        }

        val largeIds = manager.getAppWidgetIds(
            ComponentName(context, FocusDashboardLargeWidgetProvider::class.java),
        )
        if (largeIds.isNotEmpty()) {
            val views = buildLargeViews(context, prefs)
            largeIds.forEach { id -> manager.updateAppWidget(id, views) }
        }

        scheduleNextMoodRefresh(context)
    }

    fun hasAnyActiveWidgets(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        val providers = listOf(
            FocusStreakSmallWidgetProvider::class.java,
            DailyCompanionMediumWidgetProvider::class.java,
            FocusDashboardLargeWidgetProvider::class.java,
        )
        return providers.any { provider ->
            manager.getAppWidgetIds(ComponentName(context, provider)).isNotEmpty()
        }
    }

    /**
     * Schedules a single low-power inexact AlarmManager wakeup at the next mood boundary
     * (08:00, 18:00, or 22:00 local time). Cancels automatically when no widgets are pinned.
     */
    fun scheduleNextMoodRefresh(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val pendingIntent = moodRefreshPendingIntent(context)
        alarmManager.cancel(pendingIntent)

        if (!hasAnyActiveWidgets(context)) {
            return
        }

        val triggerAtMillis = computeNextMoodBoundaryMillis(Calendar.getInstance())
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
                alarmManager.setWindow(
                    AlarmManager.RTC,
                    triggerAtMillis,
                    10 * 60 * 1000L, // 10-minute battery-friendly inexact window
                    pendingIntent,
                )
            } else {
                alarmManager.set(AlarmManager.RTC, triggerAtMillis, pendingIntent)
            }
        } catch (_: SecurityException) {
            // Inexact RTC alarms do not require exact-alarm permission, but guard defensively.
        }
    }

    fun computeNextMoodBoundaryMillis(now: Calendar): Long {
        val boundaryHours = intArrayOf(8, 18, 22)
        for (hour in boundaryHours) {
            val candidate = (now.clone() as Calendar).apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (candidate.timeInMillis > now.timeInMillis + 60_000L) {
                return candidate.timeInMillis
            }
        }
        return (now.clone() as Calendar).apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 8)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private fun moodRefreshPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, FocusWidgetMoodRefreshReceiver::class.java).apply {
            action = ACTION_MOOD_REFRESH
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, MOOD_ALARM_REQUEST_CODE, intent, flags)
    }

    private fun formatDateKey(cal: Calendar): String {
        return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(cal.time)
    }

    private fun readInt(prefs: SharedPreferences, key: String, fallback: Int): Int {
        return try {
            prefs.getInt(key, fallback)
        } catch (_: ClassCastException) {
            try {
                prefs.getLong(key, fallback.toLong()).toInt()
            } catch (_: ClassCastException) {
                prefs.getString(key, null)?.toIntOrNull() ?: fallback
            }
        }
    }
}
