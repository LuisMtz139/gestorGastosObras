package com.controlobras.gestor_gastos_obras

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.controlobras.gestor_gastos_obras/files"
    private val pickFileRequestCode = 9412
    private var pendingPickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openFile" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "*/*"
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "La ruta del archivo está vacía.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            if (!file.exists()) {
                                result.error("NOT_FOUND", "El archivo no existe.", null)
                                return@setMethodCallHandler
                            }
                            val uri: Uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, mimeType)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            val chooser = Intent.createChooser(intent, "Abrir archivo con...")
                            chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("OPEN_ERROR", e.localizedMessage ?: "No se pudo abrir el archivo.", null)
                        }
                    }

                    "pickFile" -> {
                        if (pendingPickResult != null) {
                            result.error("BUSY", "Ya hay un selector de archivos abierto.", null)
                            return@setMethodCallHandler
                        }
                        pendingPickResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/pdf", "image/*", "application/octet-stream")
                            )
                        }
                        try {
                            startActivityForResult(intent, pickFileRequestCode)
                        } catch (e: Exception) {
                            pendingPickResult = null
                            result.error("PICK_ERROR", e.localizedMessage ?: "No se pudo abrir el selector.", null)
                        }
                    }

                    "getPdfPageCount" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Ruta vacía.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
                                PdfRenderer(pfd).use { renderer ->
                                    result.success(renderer.pageCount)
                                }
                            }
                        } catch (e: Exception) {
                            result.error("PDF_ERROR", e.localizedMessage ?: "No se pudo leer el PDF.", null)
                        }
                    }

                    "renderPdfPage" -> {
                        val path = call.argument<String>("path")
                        val pageIndex = call.argument<Int>("pageIndex") ?: 0
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Ruta vacía.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
                                PdfRenderer(pfd).use { renderer ->
                                    if (pageIndex < 0 || pageIndex >= renderer.pageCount) {
                                        result.error("OUT_OF_RANGE", "Página inválida.", null)
                                        return@setMethodCallHandler
                                    }
                                    renderer.openPage(pageIndex).use { page ->
                                        val scale = 2.0f
                                        val width = (page.width * scale).toInt().coerceAtMost(2400)
                                        val height = (page.height * scale).toInt().coerceAtMost(3200)
                                        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                                        bitmap.eraseColor(Color.WHITE)
                                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                        val stream = ByteArrayOutputStream()
                                        bitmap.compress(Bitmap.CompressFormat.PNG, 92, stream)
                                        bitmap.recycle()
                                        result.success(stream.toByteArray())
                                    }
                                }
                            }
                        } catch (e: Exception) {
                            result.error("PDF_RENDER_ERROR", e.localizedMessage ?: "No se pudo renderizar la página.", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickFileRequestCode) return
        val callback = pendingPickResult ?: return
        pendingPickResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            callback.success(null)
            return
        }
        try {
            val uri = data.data!!
            val name = queryDisplayName(uri) ?: "plano_${System.currentTimeMillis()}"
            val outFile = File(cacheDir, "picked_${System.currentTimeMillis()}_$name")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                }
            } ?: throw IllegalStateException("No se pudo leer el archivo seleccionado.")
            callback.success(mapOf("path" to outFile.absolutePath, "name" to name))
        } catch (e: Exception) {
            callback.error("READ_ERROR", e.localizedMessage ?: "No se pudo copiar el archivo.", null)
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) return cursor.getString(idx)
                }
            }
        return null
    }
}
