package my.id.evanalmunawar.ledga

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.widget.Toast
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Memasang APK pembaruan lewat PackageInstaller (tanpa membuka browser). */
object Updater {
    const val PREFS = "ledga_update"
    const val PENDING = "pending"

    fun install(activity: Activity, path: String, result: MethodChannel.Result) {
        // Android 8+: pengguna harus mengizinkan sekali "pasang aplikasi tidak dikenal".
        if (Build.VERSION.SDK_INT >= 26 &&
            !activity.packageManager.canRequestPackageInstalls()
        ) {
            activity.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:${activity.packageName}")
                )
            )
            result.success("permission")
            return
        }
        val context = activity.applicationContext
        Thread {
            try {
                val installer = context.packageManager.packageInstaller
                val params = PackageInstaller.SessionParams(
                    PackageInstaller.SessionParams.MODE_FULL_INSTALL
                )
                params.setAppPackageName(context.packageName)
                // Android 12+: memperbarui diri sendiri bisa tanpa konfirmasi.
                if (Build.VERSION.SDK_INT >= 31) {
                    params.setRequireUserAction(
                        PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED
                    )
                }
                val id = installer.createSession(params)
                installer.openSession(id).use { session ->
                    val apk = File(path)
                    apk.inputStream().use { input ->
                        session.openWrite("ledga.apk", 0, apk.length()).use { out ->
                            input.copyTo(out)
                            session.fsync(out)
                        }
                    }
                    context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                        .edit().putBoolean(PENDING, true).commit()
                    val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                        (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                    val status = PendingIntent.getBroadcast(
                        context, id, Intent(context, UpdateReceiver::class.java), flags
                    )
                    session.commit(status.intentSender)
                }
                activity.runOnUiThread { result.success("started") }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error("install", e.message, null) }
            }
        }.start()
    }
}

class UpdateReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            reopen(context)
            return
        }
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, -1)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                @Suppress("DEPRECATION")
                val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                if (confirm != null) {
                    context.startActivity(confirm.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
            }
            PackageInstaller.STATUS_SUCCESS -> {}
            else -> Toast.makeText(context, "Pembaruan dibatalkan / gagal", Toast.LENGTH_LONG)
                .show()
        }
    }

    /**
     * Membuka lagi aplikasi setelah diperbarui. Android 10+ sering memblokir
     * pembukaan dari latar belakang, jadi notifikasi disiapkan sebagai cadangan.
     */
    private fun reopen(context: Context) {
        val prefs = context.getSharedPreferences(Updater.PREFS, Context.MODE_PRIVATE)
        if (!prefs.getBoolean(Updater.PENDING, false)) return
        prefs.edit().remove(Updater.PENDING).apply()
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: return
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel("update", "Pembaruan", NotificationManager.IMPORTANCE_HIGH)
            )
            Notification.Builder(context, "update")
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val flags = if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        manager.notify(
            9001,
            builder.setSmallIcon(context.applicationInfo.icon)
                .setContentTitle("Ledga sudah diperbarui")
                .setContentText("Ketuk untuk membuka")
                .setContentIntent(PendingIntent.getActivity(context, 0, launch, flags))
                .setAutoCancel(true)
                .build()
        )
        try {
            context.startActivity(launch)
        } catch (_: Exception) {
        }
    }
}
