package com.yerdema.dijitaldunyam

import android.appwidget.AppWidgetManager
import android.os.Bundle
import android.content.Context
import android.content.SharedPreferences
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/// "Bugün" widget: the date, the day's events, birthdays and tasks (a dot
/// in their module color); + opens a new note.
class TodayWidgetProvider : HomeWidgetProvider() {
    private val rows = intArrayOf(
        R.id.today_row0, R.id.today_row1, R.id.today_row2, R.id.today_row3,
    )
    private val dots = intArrayOf(
        R.id.today_dot0, R.id.today_dot1, R.id.today_dot2, R.id.today_dot3,
    )
    private val lines = intArrayOf(
        R.id.today_line0, R.id.today_line1, R.id.today_line2, R.id.today_line3,
    )

    /// Dot of a line kind (`WidgetLineKind` in home_widget_snapshot.dart).
    private fun dotOf(kind: String?) = when (kind) {
        "birthday" -> R.drawable.widget_dot_birthday
        "task" -> R.drawable.widget_dot_task
        "more" -> R.drawable.widget_dot_more
        else -> R.drawable.widget_dot_event
    }

    /// Padding + brand line + date row; one line.
    private val fixedDp = 96
    private val rowDp = 25

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId), HomeWidgetPlugin.getData(context))
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val current = WidgetData.isCurrent(widgetData)
        val count = if (current) widgetData.getInt("today.count", 0) else 0
        for (id in appWidgetIds) {
            val shown = minOf(count, WidgetData.rowsThatFit(context, appWidgetManager, id, fixedDp, rowDp))
            val views = RemoteViews(context.packageName, R.layout.today_widget).apply {
                // A stale day shows no date (it would be yesterday's).
                setViewVisibility(R.id.today_day, if (current) View.VISIBLE else View.GONE)
                setTextViewText(R.id.today_day, widgetData.getString("today.day", "") ?: "")
                setTextViewText(R.id.today_weekday, if (current) widgetData.getString("today.weekday", "") ?: "" else "")
                setTextViewText(R.id.today_month, if (current) widgetData.getString("today.month", "") ?: "" else "")
                setContentDescription(R.id.today_date, widgetData.getString("today.title", "") ?: "")
                for (i in 0 until WidgetData.MAX_LINES) {
                    if (i < shown) {
                        setTextViewText(lines[i], widgetData.getString("today.line$i", "") ?: "")
                        setImageViewResource(dots[i], dotOf(widgetData.getString("today.line$i.kind", null)))
                        setViewVisibility(rows[i], View.VISIBLE)
                    } else {
                        setViewVisibility(rows[i], View.GONE)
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
