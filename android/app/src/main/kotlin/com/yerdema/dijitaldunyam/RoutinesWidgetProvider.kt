package com.yerdema.dijitaldunyam

import android.appwidget.AppWidgetManager
import android.os.Bundle
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Paint
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/// "Rutinler" widget: today's routines with a done count and progress bar;
/// a tap marks one without opening the app (Dart: onHomeWidgetTap).
class RoutinesWidgetProvider : HomeWidgetProvider() {
    private val rows = intArrayOf(
        R.id.routine_row0, R.id.routine_row1, R.id.routine_row2, R.id.routine_row3,
    )
    private val checks = intArrayOf(
        R.id.routine_check0, R.id.routine_check1, R.id.routine_check2, R.id.routine_check3,
    )
    private val names = intArrayOf(
        R.id.routine_name0, R.id.routine_name1, R.id.routine_name2, R.id.routine_name3,
    )
    private val progress = intArrayOf(
        R.id.routine_progress0, R.id.routine_progress1, R.id.routine_progress2, R.id.routine_progress3,
    )

    /// Padding + header + progress bar; one routine card with its margin.
    private val fixedDp = 58
    private val rowDp = 48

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
        val count = if (current) widgetData.getInt("routines.count", 0) else 0
        val doneCount = if (current) widgetData.getInt("routines.done", 0) else 0
        val text = context.getColor(R.color.widget_text)
        val muted = context.getColor(R.color.widget_text_muted)
        for (id in appWidgetIds) {
            val shown = minOf(count, WidgetData.rowsThatFit(context, appWidgetManager, id, fixedDp, rowDp))
            val views = RemoteViews(context.packageName, R.layout.routines_widget).apply {
                setTextViewText(R.id.routines_title, widgetData.getString("routines.title", "") ?: "")
                setOnClickPendingIntent(R.id.routines_title, WidgetData.openApp(context, "routines"))
                setOnClickPendingIntent(R.id.routines_header, WidgetData.openApp(context, "routines"))
                val showProgress = if (count > 0) View.VISIBLE else View.GONE
                setViewVisibility(R.id.routines_count, showProgress)
                setViewVisibility(R.id.routines_progress, showProgress)
                setTextViewText(R.id.routines_count, "$doneCount/$count")
                setProgressBar(R.id.routines_progress, maxOf(count, 1), doneCount, false)
                for (i in 0 until WidgetData.MAX_LINES) {
                    if (i >= shown) {
                        setViewVisibility(rows[i], View.GONE)
                        continue
                    }
                    val done = widgetData.getBoolean("routine$i.done", false)
                    setViewVisibility(rows[i], View.VISIBLE)
                    setTextViewText(names[i], widgetData.getString("routine$i.name", "") ?: "")
                    setTextColor(names[i], if (done) muted else text)
                    setInt(
                        names[i],
                        "setPaintFlags",
                        Paint.ANTI_ALIAS_FLAG or (if (done) Paint.STRIKE_THRU_TEXT_FLAG else 0),
                    )
                    setTextViewText(progress[i], widgetData.getString("routine$i.progress", "") ?: "")
                    setImageViewResource(
                        checks[i],
                        if (done) R.drawable.widget_ic_check else R.drawable.widget_ic_circle,
                    )
                    val uri = widgetData.getString("routine$i.uri", "") ?: ""
                    if (uri.isNotEmpty()) {
                        setOnClickPendingIntent(
                            rows[i],
                            HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse(uri)),
                        )
                    }
                }
                val empty = when {
                    !current -> widgetData.getString("staleHint", "")
                    count == 0 -> widgetData.getString("routines.empty", "")
                    else -> null
                }
                setTextViewText(R.id.routines_empty, empty ?: "")
                setViewVisibility(R.id.routines_empty, if (empty == null) View.GONE else View.VISIBLE)
                if (!current) {
                    setOnClickPendingIntent(R.id.routines_empty, WidgetData.openApp(context, "routines"))
                }
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
