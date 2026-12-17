package com.example.kisstokutenbrowser

import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.util.Rational
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * アプリを離れるときに自動で PiP に入る。
 * PiP 中は画面に表示されている扱いになるため、Tokuten の WebView が止まらない。
 */
class MainActivity : FlutterActivity() {
    private var pipChannel: MethodChannel? = null
    private var aspectRatio = Rational(1, 1)

    private val pipSupported by lazy {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        updatePipParams()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pipChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pip").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "setAspectRatio" -> {
                        val ratio = (call.arguments as Double).coerceIn(MIN_RATIO, MAX_RATIO)
                        aspectRatio = Rational((ratio * 1000).toInt(), 1000)
                        updatePipParams()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // Android 12 以降は setAutoEnterEnabled により自動で PiP に入る
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (!pipSupported || Build.VERSION.SDK_INT !in Build.VERSION_CODES.O..Build.VERSION_CODES.R) {
            return
        }
        try {
            enterPictureInPictureMode(buildPipParams())
        } catch (_: IllegalStateException) {
            // 端末の状態によっては PiP に入れない。その場合は通常のバックグラウンドになる
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipChannel?.invokeMethod("modeChanged", isInPictureInPictureMode)
    }

    private fun updatePipParams() {
        if (pipSupported && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            setPictureInPictureParams(buildPipParams())
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun buildPipParams(): PictureInPictureParams =
        PictureInPictureParams.Builder()
            .setAspectRatio(aspectRatio)
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) setAutoEnterEnabled(true)
            }
            .build()

    private companion object {
        // Android が PiP に許容する縦横比は 1:2.39 〜 2.39:1
        const val MIN_RATIO = 0.42
        const val MAX_RATIO = 2.38
    }
}
