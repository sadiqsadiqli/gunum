package az.gunum.app

import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var pendingText = ""

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gunum/platform").setMethodCallHandler { call, result ->
            try {
                handle(call, result)
            } catch (e: Exception) {
                result.error("platform", e.message, null)
            }
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "filesDir" -> result.success(filesDir.path)
            "shareImage" -> result.success(shareImage(call.argument<ByteArray>("png")!!, call.argument<Boolean>("instagram")!!))
            "saveText" -> {
                pendingText = call.argument<String>("text")!!
                val i = Intent(Intent.ACTION_CREATE_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/json")
                    .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                launch(i, REQ_SAVE, result)
            }
            "openText" -> {
                // Bəzi fayl menecerləri .json növünü tanımır, ona görə bütün fayllar göstərilir
                launch(Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), REQ_OPEN, result)
            }
            "notificationsAllowed" -> result.success(getSystemService(NotificationManager::class.java).areNotificationsEnabled())
            "exactAlarmsAllowed" ->
                result.success(Build.VERSION.SDK_INT < 31 || getSystemService(AlarmManager::class.java).canScheduleExactAlarms())
            "batteryUnrestricted" ->
                result.success(getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName))
            "requestBatteryUnrestricted" -> {
                try {
                    @Suppress("BatteryLife")
                    startActivity(Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")))
                } catch (e: ActivityNotFoundException) {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ---------- paylaşım ----------
    private fun shareImage(png: ByteArray, instagram: Boolean): String {
        val dir = File(cacheDir, "share").apply { mkdirs() }
        dir.listFiles()?.forEach { it.delete() }
        val file = File(dir, "gunum-${System.currentTimeMillis()}.png")
        file.writeBytes(png)
        val uri = FileProvider.getUriForFile(this, "$packageName.share", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newRawUri("", uri)
        if (instagram) {
            send.setPackage("com.instagram.android")
            return try {
                startActivity(send)
                "ok"
            } catch (e: ActivityNotFoundException) {
                "missing"
            }
        }
        startActivity(Intent.createChooser(send, "Paylaş"))
        return "ok"
    }

    // ---------- ehtiyat nüsxə ----------
    private fun launch(intent: Intent, code: Int, result: MethodChannel.Result) {
        pending?.success(null)
        pending = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, code)
        } catch (e: ActivityNotFoundException) {
            pending = null
            result.error("platform", "Bu telefonda fayl seçən tətbiq tapılmadı.", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQ_SAVE && requestCode != REQ_OPEN) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            if (requestCode == REQ_SAVE) {
                contentResolver.openOutputStream(uri, "wt")!!.use { it.write(pendingText.toByteArray()) }
                result.success(true)
            } else {
                result.success(contentResolver.openInputStream(uri)!!.use { it.readBytes().toString(Charsets.UTF_8) })
            }
        } catch (e: Exception) {
            result.error("platform", "Fayl açılmadı.", null)
        }
    }

    companion object {
        private const val REQ_SAVE = 7101
        private const val REQ_OPEN = 7102
    }
}
