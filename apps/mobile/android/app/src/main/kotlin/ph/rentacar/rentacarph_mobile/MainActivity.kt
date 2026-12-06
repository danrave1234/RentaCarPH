package ph.rentacar.rentacarph_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.pm.PackageInfoCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun onResume() {
        BackgroundNotificationSync.foreground = true
        super.onResume()
    }

    override fun onPause() {
        super.onPause()
        BackgroundNotificationSync.foreground = false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ph.rentacar.rentacarph_mobile/updater")
            .setMethodCallHandler { call, result ->
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val apk = File(requireNotNull(call.argument<String>("path"))).canonicalFile
                    require(apk == File(cacheDir, "RentaCarPH-update.apk").canonicalFile && apk.isFile) {
                        "The downloaded update is unavailable."
                    }
                    @Suppress("DEPRECATION")
                    val archive = packageManager.getPackageArchiveInfo(apk.path, 0)
                    require(archive != null && archive.packageName == packageName) {
                        "This APK is not a RentaCarPH update."
                    }
                    @Suppress("DEPRECATION")
                    val installed = packageManager.getPackageInfo(packageName, 0)
                    require(PackageInfoCompat.getLongVersionCode(archive) > PackageInfoCompat.getLongVersionCode(installed)) {
                        "This APK must be newer than the installed version."
                    }
                    val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", apk)
                    startActivity(Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "application/vnd.android.package-archive")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                    })
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INSTALL_FAILED", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ph.rentacar.rentacarph_mobile/files")
            .setMethodCallHandler { call, result ->
                if (call.method != "openPdf") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val directory = File(cacheDir.canonicalFile, "agreements")
                    val file = File(requireNotNull(call.argument<String>("path"))).canonicalFile
                    require(file.path.startsWith(directory.path + File.separator) &&
                        file.name.endsWith(".pdf") && file.isFile) {
                        "The rental agreement is unavailable."
                    }
                    val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
                    val view = Intent(Intent.ACTION_VIEW).apply {
                        setDataAndType(uri, "application/pdf")
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    if (view.resolveActivity(packageManager) == null) {
                        throw ActivityNotFoundException("No PDF viewer is installed.")
                    }
                    try {
                        startActivity(view)
                    } catch (_: ActivityNotFoundException) {
                        if (view.resolveActivity(packageManager) == null) throw ActivityNotFoundException()
                        startActivity(Intent.createChooser(view, "Open rental agreement"))
                    }
                    result.success(null)
                } catch (e: Exception) {
                    result.error("OPEN_PDF_FAILED", e.message, null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ph.rentacar.rentacarph_mobile/bg_sync")
            .setMethodCallHandler { call, result ->
                try {
                    val sync = BackgroundNotificationSync
                    when (call.method) {
                        "syncCredentials" -> {
                            sync.writeCredentials(this, BackgroundNotificationSync.Credentials(
                                requireNotNull(call.argument<String>("supabaseUrl")),
                                requireNotNull(call.argument<String>("anonKey")),
                                requireNotNull(call.argument<String>("accessToken")),
                                call.argument<String>("refreshToken").orEmpty(),
                                requireNotNull(call.argument<String>("userId"))
                            ))
                            result.success(null)
                        }
                        "clearCredentials" -> {
                            sync.clear(this)
                            result.success(null)
                        }
                        "rotatedSession" -> result.success(sync.rotatedTokens(
                            this,
                            requireNotNull(call.argument<String>("userId")),
                            requireNotNull(call.argument<String>("accessToken"))
                        ))
                        "notificationCursor" -> {
                            val cursor = sync.cursor(this, requireNotNull(call.argument<String>("userId")))
                            result.success(cursor?.let { mapOf("iso" to it.iso, "id" to it.id) })
                        }
                        "advanceNotificationCursor" -> {
                            sync.advance(this, requireNotNull(call.argument<String>("userId")),
                                BackgroundNotificationSync.Cursor(
                                    requireNotNull(call.argument<String>("iso")), null
                                )
                            )
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("BACKGROUND_SYNC_FAILED", e.message, null)
                }
            }
    }
}
