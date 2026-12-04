package com.yerdema.dijitaldunyam

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/// "Bugün" widget: the day's events, birthdays and tasks; + opens a new note.
class TodayWidgetProvider : HomeWidgetProvider() {
    private val lines = intArrayOf(
        R.id.today_line0, R.id.today_line1, R.id.today_line2, R.id.today_line3,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val current = WidgetData.isCurrent(widgetData)
        val count = if (current) widgetData.getInt("today.count", 0) else 0
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.today_widget).apply {
                setTextViewText(R.id.today_title, widgetData.getString("today.title", "") ?: "")
                for (i in 0 until WidgetData.MAX_LINES) {
                    if (i < count) {
                        setTextViewText(lines[i], widgetData.getString("today.line$i", "") ?: "")
                        setViewVisibility(lines[i], View.VISIBLE)
                    } else {
                        setViewVisibility(lines[i], View.GONE)
                    }
                }
                val empty = when {
                    !current -> widgetData.getString("staleHint", "")
                    count == 0 -> widgetData.getString("today.empty", "")
                    else -> null
                }
                setTextViewText(R.id.today_empty, empty ?: "")
                setViewVisibility(R.id.today_empty, if (empty == null) View.GONE else View.VISIBLE)
                setContentDescription(R.id.today_new_note, widgetData.getString("newNoteLabel", "") ?: "")
                setOnClickPendingIntent(R.id.today_root, WidgetData.openApp(context, "today"))
                setOnClickPendingIntent(R.id.today_new_note, WidgetData.openApp(context, "new-note"))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
