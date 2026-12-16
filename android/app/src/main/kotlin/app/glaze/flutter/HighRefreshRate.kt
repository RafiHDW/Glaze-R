package app.glaze.flutter

import android.app.Activity
import android.os.Build
import android.view.Display

/// Asks Android for the display's fastest refresh rate.
///
/// Flutter renders at whatever rate the window is given, but it never asks
/// for one. Many phones (Samsung, Xiaomi, OnePlus, Oppo) then keep an app at
/// 60 Hz on a 90/120 Hz panel. Picking the fastest mode at the current
/// resolution lets those phones scroll at their full rate.
///
/// Battery saver clears the request so the system can choose again.
object HighRefreshRate {
    fun apply(activity: Activity, powerSaveMode: Boolean) {
        try {
            val window = activity.window ?: return
            val params = window.attributes
            val wanted = if (powerSaveMode) 0 else fastestModeId(activity)
            if (wanted == null || params.preferredDisplayModeId == wanted) return
            params.preferredDisplayModeId = wanted
            window.attributes = params
        } catch (e: Exception) {
            // A display that cannot be read keeps the system default.
        }
    }

    private fun fastestModeId(activity: Activity): Int? {
        val display = displayOf(activity) ?: return null
        val current = display.mode
        return display.supportedModes
            .filter {
                it.physicalWidth == current.physicalWidth &&
                    it.physicalHeight == current.physicalHeight
            }
            .maxByOrNull { it.refreshRate }
            ?.modeId
    }

    private fun displayOf(activity: Activity): Display? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display
        } else {
            @Suppress("DEPRECATION")
            activity.windowManager.defaultDisplay
        }
}
