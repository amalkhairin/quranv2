package id.quran.alquran

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Widget layar utama "Jadwal Sholat".
 *
 * Jadwal TIDAK dihitung di sini: aplikasi (Dart, perhitungan yang sama dengan
 * jadwal dan adzan di aplikasi) mengirim jadwal 30 hari lewat [save]. Widget hanya
 * memilih sholat berikutnya, lalu memasang alarm untuk menggambar ulang tepat di
 * waktu sholat itu (dan tengah malam, untuk tanggal Hijriah). Hitung mundur
 * memakai Chronometer bawaan, jadi tidak perlu pembaruan tiap detik.
 */
class PrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) render(context, manager, id)
        scheduleNext(context)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, newOptions: Bundle) {
        render(context, manager, id)
    }

    override fun onDisabled(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(tickIntent(context))
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_TICK,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> updateAll(context)
        }
    }

    companion object {
        private const val PREFS = "prayer_widget"
        private const val KEY_DATA = "data"
        const val ACTION_TICK = "id.quran.alquran.PRAYER_WIDGET_TICK"
        const val ACTION_OPEN_PRAYER = "id.quran.alquran.OPEN_PRAYER"

        private val CELL_IDS = intArrayOf(R.id.cell_0, R.id.cell_1, R.id.cell_2, R.id.cell_3, R.id.cell_4)
        private val NAME_IDS = intArrayOf(R.id.name_0, R.id.name_1, R.id.name_2, R.id.name_3, R.id.name_4)
        private val TIME_IDS = intArrayOf(R.id.time_0, R.id.time_1, R.id.time_2, R.id.time_3, R.id.time_4)

        private const val WHITE = 0xFFFFFFFF.toInt()
        private const val WHITE_SOFT = 0xD9FFFFFF.toInt()
        private const val WHITE_PASSED = 0x80FFFFFF.toInt()

        /** Simpan jadwal dari aplikasi lalu gambar ulang semua widget. */
        fun save(context: Context, json: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_DATA, json).commit()
            updateAll(context)
        }

        fun count(context: Context): Int =
            AppWidgetManager.getInstance(context).getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java)).size

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
            for (id in ids) render(context, manager, id)
            if (ids.isNotEmpty()) scheduleNext(context)
        }

        private class Day(val key: String, val hijri: String, val times: LongArray)
        private class Schedule(val location: String, val names: List<String>, val days: List<Day>)
        private class Next(val day: Day, val index: Int, val time: Long)

        private fun load(context: Context): Schedule? = try {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_DATA, null)
            if (raw == null) null else {
                val o = JSONObject(raw)
                val names = o.getJSONArray("names").let { a -> List(a.length()) { a.getString(it) } }
                val days = o.getJSONArray("days").let { a ->
                    List(a.length()) { i ->
                        val d = a.getJSONObject(i)
                        val t = d.getJSONArray("t")
                        Day(d.getString("day"), d.optString("hijri", ""), LongArray(t.length()) { t.getLong(it) })
                    }
                }
                if (names.size != 5 || days.any { it.times.size != 5 }) null else Schedule(o.optString("location", ""), names, days)
            }
        } catch (e: Exception) {
            null
        }

        private fun Schedule.next(now: Long): Next? {
            for (d in days) for (i in d.times.indices) if (d.times[i] > now) return Next(d, i, d.times[i])
            return null
        }

        private fun timeText(ms: Long): String = SimpleDateFormat("HH:mm", Locale.US).format(Date(ms))
        private fun dayKey(ms: Long): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(ms))

        private fun render(context: Context, manager: AppWidgetManager, id: Int) {
            val options = manager.getAppWidgetOptions(id)
            // Potret: lebar = MIN_WIDTH, tinggi = MAX_HEIGHT (dalam dp).
            val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
            val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 120)
            val compact = width in 1 until 230

            val views = RemoteViews(context.packageName, if (compact) R.layout.widget_prayer_small else R.layout.widget_prayer)
            views.setOnClickPendingIntent(R.id.widget_root, openIntent(context))

            val now = System.currentTimeMillis()
            val schedule = load(context)
            val next = schedule?.next(now)
            if (schedule == null || next == null) {
                views.setViewVisibility(R.id.content, View.GONE)
                views.setViewVisibility(R.id.empty, View.VISIBLE)
                manager.updateAppWidget(id, views)
                return
            }
            views.setViewVisibility(R.id.content, View.VISIBLE)
            views.setViewVisibility(R.id.empty, View.GONE)

            views.setTextViewText(R.id.next_label, "Menuju ${schedule.names[next.index]}")
            views.setTextViewText(R.id.next_time, timeText(next.time))
            views.setChronometer(R.id.countdown, SystemClock.elapsedRealtime() + (next.time - now), "dalam %s", true)
            views.setChronometerCountDown(R.id.countdown, true)
            views.setTextViewText(R.id.location, schedule.location)

            val todayKey = dayKey(now)
            val hijri = schedule.days.firstOrNull { it.key == todayKey }?.hijri.orEmpty()

            if (compact) {
                views.setViewVisibility(R.id.location, if (height >= 120) View.VISIBLE else View.GONE)
            } else {
                views.setTextViewText(R.id.hijri, hijri)
                views.setViewVisibility(R.id.hijri, if (hijri.isEmpty()) View.GONE else View.VISIBLE)
                views.setViewVisibility(R.id.times_row, if (height >= 118) View.VISIBLE else View.GONE)
                val isToday = next.day.key == todayKey
                for (i in 0 until 5) {
                    val passed = isToday && next.day.times[i] <= now
                    views.setTextViewText(NAME_IDS[i], schedule.names[i])
                    views.setTextViewText(TIME_IDS[i], timeText(next.day.times[i]))
                    views.setTextColor(NAME_IDS[i], if (passed) WHITE_PASSED else WHITE_SOFT)
                    views.setTextColor(TIME_IDS[i], if (passed) WHITE_PASSED else WHITE)
                    views.setInt(CELL_IDS[i], "setBackgroundResource", if (i == next.index) R.drawable.widget_pill else 0)
                }
            }
            manager.updateAppWidget(id, views)
        }

        /** Gambar ulang tepat setelah sholat berikutnya, atau tengah malam kalau lebih dulu. */
        private fun scheduleNext(context: Context) {
            val am = context.getSystemService(AlarmManager::class.java) ?: return
            val now = System.currentTimeMillis()
            val midnight = Calendar.getInstance().apply {
                timeInMillis = now
                add(Calendar.DAY_OF_YEAR, 1)
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }.timeInMillis
            val next = load(context)?.next(now)?.time
            val at = minOf(next ?: midnight, midnight) + 1000
            val pi = tickIntent(context)
            // RTC (bukan _WAKEUP): tidak membangunkan HP; kalau layar mati, widget diperbarui saat layar menyala.
            try {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()) {
                    am.setExact(AlarmManager.RTC, at, pi)
                } else {
                    am.set(AlarmManager.RTC, at, pi)
                }
            } catch (e: SecurityException) {
                am.set(AlarmManager.RTC, at, pi)
            }
        }

        private fun tickIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
            context,
            1,
            Intent(context, PrayerWidgetProvider::class.java).setAction(ACTION_TICK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        private fun openIntent(context: Context): PendingIntent = PendingIntent.getActivity(
            context,
            2,
            Intent(context, MainActivity::class.java)
                .setAction(ACTION_OPEN_PRAYER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
