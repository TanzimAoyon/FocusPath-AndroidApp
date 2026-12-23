package com.example.focuspath_android_app

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    companion object {
        private const val SCREEN_LOCK_CHANNEL = "com.focuspath/screen_lock"
        private const val DEVICE_INFO_CHANNEL = "com.focuspath/device_info"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_LOCK_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startLockTask" -> {
                        try {
                            if (!isCurrentlyInLockTaskMode()) {
                                startLockTask()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "LOCK_TASK_START_FAILED",
                                e.localizedMessage ?: "Unable to start Android screen pinning.",
                                null
                            )
                        }
                    }

                    "stopLockTask" -> {
                        try {
                            if (isCurrentlyInLockTaskMode()) {
                                stopLockTask()
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error(
                                "LOCK_TASK_STOP_FAILED",
                                e.localizedMessage ?: "Unable to stop Android screen pinning.",
                                null
                            )
                        }
                    }

                    "isInLockTaskMode" -> {
                        result.success(isCurrentlyInLockTaskMode())
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEVICE_INFO_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLocalTimezone" -> {
                        result.success(TimeZone.getDefault().id)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun isCurrentlyInLockTaskMode(): Boolean {
        val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
            ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            activityManager.lockTaskModeState != ActivityManager.LOCK_TASK_MODE_NONE
        } else {
            @Suppress("DEPRECATION")
            activityManager.isInLockTaskMode
        }
    }
}
