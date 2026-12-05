package com.yerdema.dijitaldunyam

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.content.SharedPreferences
import android.net.Uri
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/// Shared helpers of the home screen widgets. Keys are written by
/// lib/features/home_widgets/domain/home_widget_snapshot.dart.
object WidgetData {
    const val MAX_LINES = 4

    /// Whether the stored rows are for today (the app writes them).
    fun isCurrent(data: SharedPreferences): Boolean {
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(Date())
        return data.getString("date", null) == today
    }

    /// How many rows of [rowDp] fit under [fixedDp] of other content in
    /// widget [id] (at least 1, at most [MAX_LINES]): no row is shown cut
    /// off; a taller widget shows more.
    fun rowsThatFit(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        fixedDp: Int,
        rowDp: Int,
    ): Int {
        val options = manager.getAppWidgetOptions(id)
        val portrait = context.resources.configuration.orientation ==
            Configuration.ORIENTATION_PORTRAIT
        // Launchers report the portrait height as the max, landscape as the min.
        val height = options.getInt(
            if (portrait) AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            else AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT,
            0,
        )
        if (height <= 0) return MAX_LINES
        return ((height - fixedDp) / rowDp).coerceIn(1, MAX_LINES)
    }

    fun openApp(context: Context, page: String) =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("sebbo://open/$page"),
        )
}
