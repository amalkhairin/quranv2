package id.quran.alquran

import android.annotation.SuppressLint
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity dibutuhkan just_audio_background agar audio tetap
// berjalan dan bisa dikendalikan dari notifikasi atau layar kunci.
class MainActivity : AudioServiceActivity() {

    private var channel: MethodChannel? = null

    /// Tab yang diminta saat aplikasi dibuka dari widget, diambil sekali oleh Flutter.
    private var pendingTab: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Hanya saat benar-benar dibuka dari widget, bukan saat activity dibuat ulang.
        if (savedInstanceState == null && takeOpenIntent(intent)) deliverTab()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (takeOpenIntent(intent)) deliverTab()
    }

    /// Kalau UI Flutter sudah siap, pindah tab sekarang. Kalau belum (aplikasi baru
    /// dibuka), permintaan tetap disimpan dan diambil lewat "takeLaunchTab".
    private fun deliverTab() {
        val tab = pendingTab ?: return
        channel?.invokeMethod("openTab", tab, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (pendingTab == tab) pendingTab = null
            }

            override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {}
            override fun notImplemented() {}
        })
    }

    private fun takeOpenIntent(intent: Intent?): Boolean {
        if (intent?.action != PrayerWidgetProvider.ACTION_OPEN_PRAYER) return false
        pendingTab = "prayer"
        intent.action = Intent.ACTION_MAIN
        return true
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alquran/system").apply {
            setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "manufacturer" -> result.success(Build.MANUFACTURER.lowercase())
                        "batteryOptimizationIgnored" -> result.success(isIgnoringBatteryOptimizations())
                        "requestIgnoreBatteryOptimizations" -> result.success(requestIgnoreBatteryOptimizations())
                        "openAutostartSettings" -> result.success(openAutostartSettings())
                        "openAppSettings" -> result.success(openAppSettings())
                        "updatePrayerWidget" -> {
                            PrayerWidgetProvider.save(applicationContext, call.arguments as String)
                            result.success(null)
                        }
                        "prayerWidgetCount" -> result.success(PrayerWidgetProvider.count(applicationContext))
                        "canPinPrayerWidget" -> result.success(canPinWidget())
                        "pinPrayerWidget" -> result.success(pinWidget())
                        "takeLaunchTab" -> {
                            result.success(pendingTab)
                            pendingTab = null
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("system", e.message, null)
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun canPinWidget(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported

    /// Minta launcher menambahkan widget (pengguna mengonfirmasi di dialog sistem).
    private fun pinWidget(): Boolean {
        if (!canPinWidget()) return false
        return AppWidgetManager.getInstance(this).requestPinAppWidget(ComponentName(this, PrayerWidgetProvider::class.java), null, null)
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    @SuppressLint("BatteryLife")
    private fun requestIgnoreBatteryOptimizations(): Boolean {
        if (isIgnoringBatteryOptimizations()) return true
        val direct = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName"))
        return tryStart(direct) || tryStart(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)) || openAppSettings()
    }

    /// Halaman "Autostart"/"Mulai otomatis" milik produsen HP. Kalau tidak ada, buka info aplikasi.
    /// Mengembalikan true kalau halaman khusus produsen berhasil dibuka.
    private fun openAutostartSettings(): Boolean {
        val candidates = listOf(
            "com.miui.securitycenter" to "com.miui.permcenter.autostart.AutoStartManagementActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.permission.startup.StartupAppListActivity",
            "com.coloros.safecenter" to "com.coloros.safecenter.startupapp.StartupAppListActivity",
            "com.oplus.safecenter" to "com.oplus.safecenter.permission.startup.StartupAppListActivity",
            "com.oppo.safe" to "com.oppo.safe.permission.startup.StartupAppListActivity",
            "com.vivo.permissionmanager" to "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
            "com.iqoo.secure" to "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity",
            "com.huawei.systemmanager" to "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity",
            "com.huawei.systemmanager" to "com.huawei.systemmanager.optimize.process.ProtectActivity",
            "com.asus.mobilemanager" to "com.asus.mobilemanager.autostart.AutoStartActivity",
            "com.letv.android.letvsafe" to "com.letv.android.letvsafe.AutobootManageActivity",
        )
        for ((pkg, cls) in candidates) {
            if (tryStart(Intent().setComponent(ComponentName(pkg, cls)))) return true
        }
        openAppSettings()
        return false
    }

    private fun openAppSettings(): Boolean =
        tryStart(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))

    private fun tryStart(intent: Intent): Boolean = try {
        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: Exception) {
        false
    }
}
