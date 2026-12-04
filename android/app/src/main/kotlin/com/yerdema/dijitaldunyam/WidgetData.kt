package com.yerdema.dijitaldunyam

import android.content.Context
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

    fun openApp(context: Context, page: String) =
        HomeWidgetLaunchIntent.getActivity(
            context,
            MainActivity::class.java,
            Uri.parse("sebbo://open/$page"),
        )
}
