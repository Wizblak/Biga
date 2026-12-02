package app.biga.player

import android.content.ContentUris
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.ByteOrder
import java.util.concurrent.Executors

/**
 * Biga's only native code: reads the device music library from MediaStore,
 * album art and file tags. audio_service requires AudioServiceActivity.
 */
class MainActivity : AudioServiceActivity() {
    companion object {
        // Process-wide, never shut down: the Flutter engine outlives this
        // activity while music plays in the background (app swiped away), and
        // still asks for artwork and loudness for the next songs. A pool tied
        // to the activity would reject that work and crash the app.
        private val io = Executors.newFixedThreadPool(3)
        private val main = Handler(Looper.getMainLooper())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.biga/media")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
                    "querySongs" -> background(result) { querySongs() }
                    "artwork" -> {
                        val uri = call.argument<String>("uri") ?: return@setMethodCallHandler result.success(null)
                        val size = call.argument<Int>("size") ?: 512
                        background(result) { artwork(uri, size) }
                    }
                    "loudness" -> {
                        val uri = call.argument<String>("uri") ?: return@setMethodCallHandler result.success(null)
                        background(result) { loudness(uri) }
                    }
                    "readTags" -> {
                        val path = call.argument<String>("path") ?: return@setMethodCallHandler result.success(null)
                        background(result) { readTags(path) }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: SecurityException) {
                main.post { result.error("PERMISSION", "Music access was not granted.", null) }
            } catch (e: Throwable) {
                // Includes OutOfMemoryError from a huge embedded cover.
                main.post { result.error("FAILED", e.message, null) }
            }
        }
    }

    private fun querySongs(): List<Map<String, Any?>> {
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.DISPLAY_NAME,
            @Suppress("DEPRECATION") MediaStore.Audio.Media.DATA,
        )
        // Music files of at least 10 seconds; skips ringtones and notification sounds.
        var selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= 10000"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            selection += " AND ${MediaStore.Audio.Media.IS_PENDING} = 0"
        }
        val genres = genreMap()
        val rows = ArrayList<Map<String, Any?>>()
        applicationContext.contentResolver.query(collection, projection.toTypedArray(), selection, null, null)?.use { c ->
            val id = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val title = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artist = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val album = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumId = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val duration = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val added = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            val track = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TRACK)
            val year = c.getColumnIndexOrThrow(MediaStore.Audio.Media.YEAR)
            val mime = c.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)
            val name = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
            @Suppress("DEPRECATION")
            val data = c.getColumnIndex(MediaStore.Audio.Media.DATA)
            while (c.moveToNext()) {
                val songId = c.getLong(id)
                rows.add(
                    mapOf(
                        "id" to songId,
                        "uri" to ContentUris.withAppendedId(collection, songId).toString(),
                        "title" to c.getString(title),
                        "artist" to c.getString(artist),
                        "album" to c.getString(album),
                        "albumId" to c.getLong(albumId),
                        "durationMs" to c.getLong(duration),
                        "dateAddedMs" to c.getLong(added) * 1000L,
                        "track" to c.getInt(track),
                        "year" to c.getInt(year),
                        "mime" to c.getString(mime),
                        "displayName" to c.getString(name),
                        "path" to if (data >= 0) c.getString(data) else null,
                        "genre" to genres[songId],
                    )
                )
            }
        }
        return rows
    }

    /** Song id -> genre name. The Genres table works on every Android version. */
    private fun genreMap(): Map<Long, String> {
        val map = HashMap<Long, String>()
        try {
            applicationContext.contentResolver.query(
                MediaStore.Audio.Genres.EXTERNAL_CONTENT_URI,
                arrayOf(MediaStore.Audio.Genres._ID, MediaStore.Audio.Genres.NAME),
                null, null, null,
            )?.use { g ->
                while (g.moveToNext()) {
                    val genreId = g.getLong(0)
                    val name = g.getString(1) ?: continue
                    applicationContext.contentResolver.query(
                        MediaStore.Audio.Genres.Members.getContentUri("external", genreId),
                        arrayOf(MediaStore.Audio.Genres.Members.AUDIO_ID),
                        null, null, null,
                    )?.use { m ->
                        while (m.moveToNext()) map[m.getLong(0)] = name
                    }
                }
            }
        } catch (_: Exception) {
            // Genres are optional; the library still loads without them.
        }
        return map
    }

    /**
     * Approximate loudness (RMS, in dBFS) for volume normalization. Decodes three
     * 6-second windows instead of the whole file, so it takes well under a second.
     */
    private fun loudness(uriString: String): Double? {
        val uri = Uri.parse(uriString)
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            if (uri.scheme == "file") extractor.setDataSource(uri.path ?: return null) else extractor.setDataSource(applicationContext, uri, null)
            var track = -1
            var format: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val f = extractor.getTrackFormat(i)
                if (f.getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true) {
                    track = i
                    format = f
                    break
                }
            }
            if (track < 0 || format == null) return null
            extractor.selectTrack(track)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: return null
            val durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) else 0L
            val dec = MediaCodec.createDecoderByType(mime)
            codec = dec
            dec.configure(format, null, null, 0)
            dec.start()

            var sumSq = 0.0
            var count = 0L
            var floatPcm = false
            val info = MediaCodec.BufferInfo()
            val windows = if (durationUs > 30_000_000L) listOf(0.25, 0.5, 0.75) else listOf(0.0)
            val windowUs = 6_000_000L
            for (w in windows) {
                extractor.seekTo((durationUs * w).toLong(), MediaExtractor.SEEK_TO_CLOSEST_SYNC)
                dec.flush()
                var inputDone = false
                var firstPts = -1L
                var guard = 0
                while (guard++ < 3000) {
                    if (!inputDone) {
                        val inIdx = dec.dequeueInputBuffer(5000)
                        if (inIdx >= 0) {
                            val buf = dec.getInputBuffer(inIdx)
                            val size = if (buf == null) -1 else extractor.readSampleData(buf, 0)
                            if (size < 0) {
                                dec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                inputDone = true
                            } else {
                                dec.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                                extractor.advance()
                            }
                        }
                    }
                    val outIdx = dec.dequeueOutputBuffer(info, 5000)
                    if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                        val of = dec.outputFormat
                        floatPcm = of.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                            of.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                    } else if (outIdx >= 0) {
                        val out = dec.getOutputBuffer(outIdx)
                        if (out != null && info.size > 0) {
                            out.position(info.offset)
                            out.limit(info.offset + info.size)
                            val ordered = out.slice().order(ByteOrder.nativeOrder())
                            if (floatPcm) {
                                val fb = ordered.asFloatBuffer()
                                while (fb.hasRemaining()) {
                                    val v = fb.get().toDouble()
                                    sumSq += v * v
                                    count++
                                }
                            } else {
                                val sb = ordered.asShortBuffer()
                                while (sb.hasRemaining()) {
                                    val v = sb.get() / 32768.0
                                    sumSq += v * v
                                    count++
                                }
                            }
                        }
                        if (firstPts < 0) firstPts = info.presentationTimeUs
                        val eos = (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                        dec.releaseOutputBuffer(outIdx, false)
                        if (eos || info.presentationTimeUs - firstPts >= windowUs) break
                    }
                }
            }
            if (count == 0L) return null
            val rms = Math.sqrt(sumSq / count)
            if (rms <= 1e-6) return null
            return 20.0 * Math.log10(rms)
        } catch (_: Exception) {
            return null
        } finally {
            try { codec?.stop() } catch (_: Exception) {}
            try { codec?.release() } catch (_: Exception) {}
            try { extractor.release() } catch (_: Exception) {}
        }
    }

    private fun artwork(uriString: String, size: Int): ByteArray? {
        val uri = Uri.parse(uriString)
        var bitmap: Bitmap? = null
        if (uri.scheme == "content" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            bitmap = try {
                applicationContext.contentResolver.loadThumbnail(uri, Size(size, size), null)
            } catch (_: Exception) {
                null
            }
        }
        if (bitmap == null) {
            val retriever = MediaMetadataRetriever()
            try {
                if (uri.scheme == "file") retriever.setDataSource(uri.path ?: return null) else retriever.setDataSource(applicationContext, uri)
                val bytes = retriever.embeddedPicture ?: return null
                bitmap = decodeScaled(bytes, size)
            } catch (_: Exception) {
                return null
            } finally {
                try { retriever.release() } catch (_: Exception) {}
            }
        }
        val bmp = bitmap ?: return null
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.JPEG, 88, out)
        bmp.recycle()
        return out.toByteArray()
    }

    private fun decodeScaled(bytes: ByteArray, size: Int): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        var sample = 1
        while (bounds.outWidth / (sample * 2) >= size && bounds.outHeight / (sample * 2) >= size) sample *= 2
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, BitmapFactory.Options().apply { inSampleSize = sample })
    }

    private fun readTags(path: String): Map<String, Any?> {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(path)
            fun s(key: Int) = r.extractMetadata(key)
            return mapOf(
                "title" to s(MediaMetadataRetriever.METADATA_KEY_TITLE),
                "artist" to s(MediaMetadataRetriever.METADATA_KEY_ARTIST),
                "album" to s(MediaMetadataRetriever.METADATA_KEY_ALBUM),
                "durationMs" to s(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull(),
                "track" to s(MediaMetadataRetriever.METADATA_KEY_CD_TRACK_NUMBER)?.substringBefore('/')?.trim()?.toIntOrNull(),
                "year" to s(MediaMetadataRetriever.METADATA_KEY_YEAR)?.toIntOrNull(),
                "genre" to s(MediaMetadataRetriever.METADATA_KEY_GENRE),
            )
        } finally {
            try { r.release() } catch (_: Exception) {}
        }
    }
}
