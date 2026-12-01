package app.lingling.ling_app

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.net.Uri
import android.net.ConnectivityManager
import android.net.Network
import android.content.Context
import io.flutter.plugin.common.EventChannel
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.security.KeyStore
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import javax.net.ssl.HttpsURLConnection
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import org.bouncycastle.crypto.generators.Argon2BytesGenerator
import org.bouncycastle.crypto.params.Argon2Parameters

class DeviceServices(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "app.lingling/device")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var picker: MethodChannel.Result? = null
    private val requestCode = 4821
    private val connectivity = EventChannel(messenger, "app.lingling/connectivity")
    private val networks = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private val updateEvents = EventChannel(messenger, "app.lingling/update-progress")
    private var updateSink: EventChannel.EventSink? = null
    @Volatile private var activeDownload: AtomicBoolean? = null
    @Volatile private var activeConnection: HttpURLConnection? = null

    init {
        updateEvents.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) { updateSink = events }
            override fun onCancel(arguments: Any?) { updateSink = null }
        })
        connectivity.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                fun send() { main.post { events.success(networks.activeNetwork != null) } }
                networkCallback = object : ConnectivityManager.NetworkCallback() {
                    override fun onAvailable(network: Network) { send() }
                    override fun onLost(network: Network) { send() }
                }
                networks.registerDefaultNetworkCallback(networkCallback!!)
                send()
            }
            override fun onCancel(arguments: Any?) {
                networkCallback?.let { networks.unregisterNetworkCallback(it) }
                networkCallback = null
            }
        })
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "pickImage" -> {
                    if (picker != null) result.error("BUSY", "正在选择图片", null)
                    else {
                        picker = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                type = "image/*"
                                addCategory(Intent.CATEGORY_OPENABLE)
                                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png", "image/webp", "image/heic", "image/heif"))
                            }
                            activity.startActivityForResult(intent, requestCode)
                        } catch (e: Exception) { picker = null; result.error("PICK_FAILED", "无法打开图片选择器", null) }
                    }
                }
                "read", "write", "verifyCredential", "prepareImage" -> worker.execute {
                    try {
                        val value: Any? = when (call.method) {
                            "read" -> read(call.argument<String>("key")!!)
                            "write" -> { write(call.argument<String>("key")!!, call.argument<String>("value")!!); null }
                            "verifyCredential" -> verify(call.argument<String>("password")!!, call.argument<String>("hash")!!)
                            else -> prepare(call.argument<ByteArray>("bytes")!!)
                        }
                        main.post { result.success(value) }
                    } catch (e: Exception) {
                        main.post { result.error("DEVICE_SERVICE_FAILED", "本机处理失败，请重试", null) }
                    }
                }
                "getAppVersion" -> {
                    @Suppress("DEPRECATION")
                    val info = activity.packageManager.getPackageInfo(activity.packageName, 0)
                    @Suppress("DEPRECATION")
                    val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                    result.success("${info.versionName}+$code")
                }
                "openUrl" -> {
                    try {
                        val uri = Uri.parse(call.argument<String>("url"))
                        require(uri.scheme == "https" && !uri.host.isNullOrEmpty())
                        activity.startActivity(Intent(Intent.ACTION_VIEW, uri))
                        result.success(null)
                    } catch (e: Exception) { result.error("OPEN_FAILED", "无法打开下载链接", null) }
                }
                "cachedUpdate" -> {
                    worker.execute {
                        try {
                            val version = call.argument<String>("version")!!
                            val file = updateFile(version, call.argument<String>("url")!!)
                            val valid = file.isFile && validUpdate(file, version)
                            if (file.exists() && !valid) file.delete()
                            main.post { result.success(valid) }
                        } catch (e: Exception) { main.post { result.error("INVALID_RELEASE", "无效的发布信息", null) } }
                    }
                }
                "downloadUpdate" -> {
                    val cancellation = AtomicBoolean(false)
                    if (activeDownload != null) { result.error("BUSY", "正在下载", null); return@setMethodCallHandler }
                    activeDownload = cancellation
                    worker.execute {
                        try {
                            val version = call.argument<String>("version")!!
                            val file = updateFile(version, call.argument<String>("url")!!)
                            if (!file.exists()) downloadUpdate(call.argument<String>("url")!!, file, cancellation,
                                call.argument<Number>("sizeBytes")?.toLong() ?: 0)
                            if (!validUpdate(file, version)) { file.delete(); error("Invalid package") }
                            main.post { result.success(null) }
                        } catch (e: Exception) {
                            val code = if (cancellation.get()) "CANCELLED" else "DOWNLOAD_FAILED"
                            main.post { result.error(code, "下载失败，请重试", null) }
                        } finally {
                            activeConnection = null
                            activeDownload = null
                        }
                    }
                }
                "cancelUpdate" -> {
                    activeDownload?.set(true)
                    activeConnection?.disconnect()
                    result.success(null)
                }
                "installUpdate" -> worker.execute {
                    try {
                        val version = call.argument<String>("version")!!
                        val file = updateFile(version, call.argument<String>("url")!!)
                        require(file.isFile && file.length() > 0 && validUpdate(file, version))
                        main.post {
                            try {
                                val uri = Uri.Builder().scheme("content")
                                    .authority("${activity.packageName}.updates")
                                    .appendPath(file.name).build()
                                val intent = Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                                    data = uri
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                                activity.startActivity(intent)
                                result.success(null)
                            } catch (e: Exception) { result.error("INSTALL_FAILED", "无法打开系统安装器", null) }
                        }
                    } catch (e: Exception) { main.post { result.error("INVALID_APK", "安装包校验失败", null) } }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun updateFile(version: String, url: String): File {
        require(version.matches(Regex("[0-9]+\\.[0-9]+\\.[0-9]+(?:\\+[0-9]+)?")))
        val source = URL(url)
        require(source.protocol == "https" && source.host.isNotBlank() && source.userInfo == null)
        val digest = MessageDigest.getInstance("SHA-256").digest("$version\n$url".toByteArray())
        val name = digest.joinToString("") { "%02x".format(it) }
        return File(File(activity.cacheDir, "updates").apply { mkdirs() }, "$name.apk")
    }

    private fun downloadUpdate(url: String, target: File, cancelled: AtomicBoolean, expectedSize: Long) {
        val partial = File(target.parentFile, "${target.name}.part")
        partial.delete()
        try {
            var address = URL(url)
            var connection: HttpsURLConnection? = null
            for (hop in 0..5) {
                require(address.protocol == "https" && address.host.isNotBlank() && address.userInfo == null)
                val next = address.openConnection() as HttpsURLConnection
                next.instanceFollowRedirects = false
                next.connectTimeout = 15000
                next.readTimeout = 30000
                activeConnection = next
                val status = next.responseCode
                if (status in 300..399) {
                    require(hop < 5)
                    val location = next.getHeaderField("Location") ?: error("Missing redirect")
                    address = URL(address, location)
                    next.disconnect()
                } else {
                    require(status == 200)
                    connection = next
                    break
                }
            }
            val source = connection ?: error("Too many redirects")
            val length = source.contentLengthLong
            val total = if (length > 0) length else expectedSize
            require(total in 0..500000000)
            var received = 0L
            source.inputStream.use { input ->
                partial.outputStream().use { output ->
                    val buffer = ByteArray(65536)
                    while (true) {
                        if (cancelled.get()) error("Cancelled")
                        val count = input.read(buffer)
                        if (count < 0) break
                        received += count
                        require(received <= 500000000)
                        output.write(buffer, 0, count)
                        val done = received
                        main.post { updateSink?.success(mapOf("downloaded" to done, "total" to total)) }
                    }
                }
            }
            require(!cancelled.get() && received > 0 && (length < 0 || received == length))
            require(partial.renameTo(target))
            source.disconnect()
        } finally {
            partial.delete()
            activeConnection?.disconnect()
        }
    }

    @Suppress("DEPRECATION")
    private fun validUpdate(file: File, version: String): Boolean {
        val manager = activity.packageManager
        val flag = if (Build.VERSION.SDK_INT >= 28) android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES
            else android.content.pm.PackageManager.GET_SIGNATURES
        val archive = manager.getPackageArchiveInfo(file.absolutePath, flag) ?: return false
        val current = manager.getPackageInfo(activity.packageName, flag)
        if (archive.packageName != activity.packageName) return false
        val code = if (Build.VERSION.SDK_INT >= 28) archive.longVersionCode else archive.versionCode.toLong()
        if (if ('+' in version) "${archive.versionName}+$code" != version else archive.versionName != version) return false
        val archiveSigners = if (Build.VERSION.SDK_INT >= 28) archive.signingInfo?.apkContentsSigners else archive.signatures
        val currentSigners = if (Build.VERSION.SDK_INT >= 28) current.signingInfo?.apkContentsSigners else current.signatures
        if (archiveSigners.isNullOrEmpty() || currentSigners.isNullOrEmpty()) return false
        return archiveSigners.map { it.toByteArray().toList() }.toSet() == currentSigners.map { it.toByteArray().toList() }.toSet()
    }

    fun onActivityResult(request: Int, code: Int, data: Intent?): Boolean {
        if (request != requestCode) return false
        val result = picker ?: return true
        picker = null
        val uri = data?.data
        if (code != Activity.RESULT_OK || uri == null) { result.success(null); return true }
        worker.execute {
            try {
                val bytes = activity.contentResolver.openInputStream(uri)!!.use { input ->
                    val out = ByteArrayOutputStream()
                    val buffer = ByteArray(32768)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        require(out.size() + count <= 50 * 1024 * 1024)
                        out.write(buffer, 0, count)
                    }
                    out.toByteArray()
                }
                val image = prepare(bytes)
                main.post { result.success(image) }
            } catch (e: Exception) { main.post { result.error("INVALID_IMAGE", "无法处理这张图片，请选择其他图片", null) } }
        }
        return true
    }

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val alias = "lingling.local.v1"
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        return generator.generateKey()
    }

    private fun file(name: String): AtomicFile {
        require(name.matches(Regex("[a-zA-Z0-9_.-]{1,160}")))
        val dir = File(activity.noBackupFilesDir, "secure-documents").apply { mkdirs() }
        return AtomicFile(File(dir, name))
    }

    private fun read(name: String): String? {
        val file = file(name)
        if (!file.baseFile.exists()) return null
        val bytes = file.readFully()
        require(bytes.size > 28)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
        cipher.updateAAD(name.toByteArray(Charsets.UTF_8))
        return cipher.doFinal(bytes.copyOfRange(12, bytes.size)).toString(Charsets.UTF_8)
    }

    private fun write(name: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD(name.toByteArray(Charsets.UTF_8))
        val bytes = cipher.iv + cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val file = file(name)
        val output = file.startWrite()
        try { output.write(bytes); file.finishWrite(output) }
        catch (e: Exception) { file.failWrite(output); throw e }
    }

    private fun verify(password: String, hash: String): Boolean {
        val parts = hash.split('$')
        require(parts.size == 6 && parts[1] == "argon2id" && parts[2] == "v=19" && parts[3] == "m=65536,t=3,p=1")
        val salt = Base64.decode(parts[4], Base64.NO_WRAP)
        val expected = Base64.decode(parts[5], Base64.NO_WRAP)
        require(salt.size == 16 && expected.size == 32 && password.length <= 4096)
        val params = Argon2Parameters.Builder(Argon2Parameters.ARGON2_id).withVersion(Argon2Parameters.ARGON2_VERSION_13)
            .withMemoryAsKB(65536).withIterations(3).withParallelism(1).withSalt(salt).build()
        val generator = Argon2BytesGenerator().apply { init(params) }
        val actual = ByteArray(32)
        val input = password.toByteArray(Charsets.UTF_8)
        try { generator.generateBytes(input, actual); return MessageDigest.isEqual(expected, actual) }
        finally { input.fill(0); actual.fill(0); params.clear() }
    }

    private fun prepare(bytes: ByteArray): Map<String, Any> {
        require(bytes.size <= 50 * 1024 * 1024)
        val started = android.os.SystemClock.elapsedRealtime()
        var bitmap: Bitmap
        if (Build.VERSION.SDK_INT >= 28) {
            bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(ByteBuffer.wrap(bytes))) { decoder, info, _ ->
                require(info.mimeType in setOf("image/jpeg", "image/png", "image/webp", "image/heic", "image/heif"))
                val scale = minOf(1.0, 1600.0 / maxOf(info.size.width, info.size.height))
                decoder.setTargetSize(maxOf(1, (info.size.width * scale).toInt()), maxOf(1, (info.size.height * scale).toInt()))
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            }
        } else {
            val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
            require(options.outMimeType in setOf("image/jpeg", "image/png", "image/webp") && options.outWidth > 0)
            var sample = 1
            while (maxOf(options.outWidth, options.outHeight) / (sample * 2) >= 1600) sample *= 2
            options.inJustDecodeBounds = false; options.inSampleSize = sample
            bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options) ?: error("decode")
            val orientation = try { ExifInterface(bytes.inputStream()).getAttributeInt(ExifInterface.TAG_ORIENTATION, 1) } catch (e: Exception) { 1 }
            val matrix = Matrix()
            when (orientation) {
                2 -> matrix.setScale(-1f, 1f)
                3 -> matrix.setRotate(180f)
                4 -> matrix.setScale(1f, -1f)
                5 -> { matrix.setRotate(90f); matrix.postScale(-1f, 1f) }
                6 -> matrix.setRotate(90f)
                7 -> { matrix.setRotate(270f); matrix.postScale(-1f, 1f) }
                8 -> matrix.setRotate(270f)
            }
            if (!matrix.isIdentity) {
                val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
                if (rotated !== bitmap) bitmap.recycle()
                bitmap = rotated
            }
            val scale = minOf(1.0, 1600.0 / maxOf(bitmap.width, bitmap.height))
            if (scale < 1) {
                val scaled = Bitmap.createScaledBitmap(bitmap, maxOf(1, (bitmap.width * scale).toInt()), maxOf(1, (bitmap.height * scale).toInt()), true)
                bitmap.recycle(); bitmap = scaled
            }
        }
        try {
            for (quality in intArrayOf(80, 70, 60)) {
                val output = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.JPEG, quality, output)
                require(android.os.SystemClock.elapsedRealtime() - started <= 3000)
                if (output.size() <= 2 * 1024 * 1024) return mapOf("bytes" to output.toByteArray(), "width" to bitmap.width, "height" to bitmap.height)
            }
            error("image too large")
        } finally { bitmap.recycle() }
    }

    fun dispose() {
        networkCallback?.let { networks.unregisterNetworkCallback(it) }
        networkCallback = null
        connectivity.setStreamHandler(null)
        channel.setMethodCallHandler(null)
        picker?.error("CANCELLED", "选择已取消", null)
        picker = null
        worker.shutdown()
    }
}
