package com.sevanest.customer

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        lockPhoneToPortrait(resources.configuration)
        super.onCreate(savedInstanceState)
        // The launcher icon can stack a second copy on a running task (e.g. while checkout is on
        // top), which would start again at the splash. Close it and show the task as it was.
        if (!isTaskRoot && intent.action == Intent.ACTION_MAIN &&
            intent.hasCategory(Intent.CATEGORY_LAUNCHER)
        ) {
            finish()
            return
        }
        // The backend sends every push with channel_id "sevanest_high_importance". If the channel
        // does not exist Android falls back to a quiet default one, so create it here (idempotent).
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                "sevanest_high_importance",
                "SevaNest alerts",
                NotificationManager.IMPORTANCE_HIGH,
            )
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    // Back on the first screen: keep the app running in the background. The default finishes the
    // activity, so the next open would replay the splash. Removing it from Recents still ends it.
    override fun popSystemNavigator(): Boolean {
        moveTaskToBack(true)
        return true
    }

    // A foldable can switch between phone and tablet size while running.
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        lockPhoneToPortrait(newConfig)
    }

    // Phones are portrait only; tablets (600 dp and wider) keep rotating.
    private fun lockPhoneToPortrait(config: Configuration) {
        requestedOrientation = if (config.smallestScreenWidthDp < 600) {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        } else {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
    }

    // Dev "Push diagnostics" screen: notifications switch, channel importance (-1 = missing), device.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sevanest/push_diag")
            .setMethodCallHandler { call, result ->
                if (call.method != "state") return@setMethodCallHandler result.notImplemented()
                var importance = -1
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    importance = getSystemService(NotificationManager::class.java)
                        .getNotificationChannel("sevanest_high_importance")?.importance ?: -1
                }
                result.success(
                    mapOf(
                        "enabled" to NotificationManagerCompat.from(this).areNotificationsEnabled(),
                        "channelImportance" to importance,
                        "model" to "${Build.MANUFACTURER} ${Build.MODEL}",
                        "androidVersion" to "${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})",
                    ),
                )
            }
    }
}
