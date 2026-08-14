package com.example.skymusic

import android.util.Log
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.Cookie
import okhttp3.CookieJar
import okhttp3.HttpUrl
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Response
import org.schabi.newpipe.extractor.localization.ContentCountry
import org.schabi.newpipe.extractor.localization.Localization
import org.schabi.newpipe.extractor.stream.StreamType
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.TimeUnit

class MainActivity : AudioServiceActivity() {

    private val CHANNEL = "com.example.skymusic/native"
    private val scope = CoroutineScope(Dispatchers.IO)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        try {
            NewPipe.init(SkyMusicDownloader.instance, Localization.DEFAULT, ContentCountry("US"))
        } catch (e: Exception) {
            Log.w("SkyMusicNative", "NewPipe ya inicializado: ${e.message}")
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {

                "getStreamUrl" -> {
                    val videoId = call.argument<String>("videoId") ?: run {
                        result.error("INVALID_ARG", "videoId is required", null)
                        return@setMethodCallHandler
                    }
                    scope.launch {
                        try {
                            val url = getStreamUrlNative(videoId)
                            withContext(Dispatchers.Main) {
                                if (url != null) result.success(url)
                                else result.error("NO_STREAM", "No audio stream found for $videoId", null)
                            }
                        } catch (e: Exception) {
                            Log.e("SkyMusicNative", "Error en getStreamUrlNative: ${e.message}", e)
                            withContext(Dispatchers.Main) {
                                result.error("EXTRACT_ERROR", e.message, null)
                            }
                        }
                    }
                }

                "searchVideos" -> {
                    val query = call.argument<String>("query") ?: run {
                        result.error("INVALID_ARG", "query is required", null)
                        return@setMethodCallHandler
                    }
                    scope.launch {
                        try {
                            val results = searchVideosNative(query)
                            withContext(Dispatchers.Main) {
                                result.success(results)
                            }
                        } catch (e: Exception) {
                            Log.e("SkyMusicNative", "Error en searchVideosNative: ${e.message}", e)
                            withContext(Dispatchers.Main) {
                                result.error("SEARCH_ERROR", e.message, null)
                            }
                        }
                    }
                }

                "scanFile" -> {
                    val path = call.argument<String>("path")
                    if (path != null) {
                        android.media.MediaScannerConnection.scanFile(
                            applicationContext,
                            arrayOf(path),
                            null
                        ) { scanPath, uri ->
                            Log.i("SkyMusicNative", "MediaScanner escaneó $scanPath -> $uri")
                        }
                        result.success(true)
                    } else {
                        result.error("INVALID_ARG", "path is required", null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun getStreamUrlNative(videoId: String): String? {
        val youtube = ServiceList.YouTube
        val urlsToTry = listOf(
            "https://www.youtube.com/watch?v=$videoId",
            "https://www.youtube.com/embed/$videoId",
            "https://music.youtube.com/watch?v=$videoId"
        )

        for (targetUrl in urlsToTry) {
            try {
                val extractor = youtube.getStreamExtractor(targetUrl)
                try {
                    extractor.fetchPage()
                } catch (e1: Exception) {
                    try {
                        extractor.fetchPage()
                    } catch (e2: Exception) {
                        continue
                    }
                }

                val audioStreams = extractor.audioStreams ?: emptyList()
                if (audioStreams.isNotEmpty()) {
                    val m4aStream = audioStreams
                        .filter { it.format?.toString()?.contains("m4a", ignoreCase = true) == true
                                || it.format?.toString()?.contains("mpeg", ignoreCase = true) == true
                                || it.format?.mimeType?.contains("mp4", ignoreCase = true) == true }
                        .maxByOrNull { it.averageBitrate }

                    val bestStream = m4aStream ?: audioStreams.maxByOrNull { it.averageBitrate }
                    if (bestStream?.content != null) {
                        Log.i("SkyMusicNative", "Stream audio exitoso con URL: $targetUrl")
                        return bestStream.content
                    }
                }

                val videoStreams = extractor.videoStreams ?: emptyList()
                if (videoStreams.isNotEmpty()) {
                    val mp4Stream = videoStreams
                        .filter { it.format?.toString()?.contains("mp4", ignoreCase = true) == true }
                        .firstOrNull()
                    val bestVideo = mp4Stream ?: videoStreams.firstOrNull()
                    if (bestVideo?.content != null) {
                        Log.i("SkyMusicNative", "Stream muxed exitoso con URL: $targetUrl")
                        return bestVideo.content
                    }
                }

                val hls = extractor.hlsUrl
                if (!hls.isNullOrEmpty()) {
                    Log.i("SkyMusicNative", "Stream HLS exitoso con URL: $targetUrl")
                    return hls
                }
            } catch (e: Exception) {
                Log.w("SkyMusicNative", "Falló extracción para $targetUrl: ${e.message}")
            }
        }
        return null
    }

    private fun searchVideosNative(query: String): List<Map<String, Any>> {
        val youtube = ServiceList.YouTube
        val searchExtractor = youtube.getSearchExtractor(query)
        
        try {
            searchExtractor.fetchPage()
        } catch (e: Exception) {
            try {
                searchExtractor.fetchPage()
            } catch (e2: Exception) {
            }
        }

        val items = try {
            searchExtractor.initialPage?.items ?: emptyList()
        } catch (e: Exception) {
            emptyList()
        }
        val results = mutableListOf<Map<String, Any>>()

        for (item in items.take(15)) {
            try {
                val streamItem = item as? org.schabi.newpipe.extractor.stream.StreamInfoItem
                    ?: continue
                if (streamItem.streamType != StreamType.VIDEO_STREAM &&
                    streamItem.streamType != StreamType.LIVE_STREAM) continue

                val id = extractVideoId(streamItem.url)
                if (id.isNullOrEmpty()) continue

                results.add(
                    mapOf(
                        "id" to id,
                        "title" to (streamItem.name ?: ""),
                        "artist" to (streamItem.uploaderName ?: ""),
                        "duration" to (streamItem.duration.toInt()),
                        "thumbnail" to (streamItem.thumbnails.firstOrNull()?.url ?: ""),
                    )
                )
            } catch (_: Exception) {
                continue
            }
        }
        return results
    }

    private fun extractVideoId(url: String?): String? {
        if (url == null) return null
        val patterns = listOf(
            Regex("(?:v=|youtu\\.be/|/v/|/embed/|/shorts/)([\\w-]{11})"),
            Regex("([\\w-]{11})")
        )
        for (pattern in patterns) {
            val match = pattern.find(url)
            if (match != null) return match.groupValues[1]
        }
        return null
    }
}

class SkyMusicDownloader private constructor() : Downloader() {

    private val cookieStore = ConcurrentHashMap<String, MutableList<Cookie>>()

    private val client = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .writeTimeout(15, TimeUnit.SECONDS)
        .followRedirects(true)
        .followSslRedirects(true)
        .cookieJar(object : CookieJar {
            override fun saveFromResponse(url: HttpUrl, cookies: List<Cookie>) {
                val host = url.host
                val existing = cookieStore.getOrPut(host) { mutableListOf() }
                existing.addAll(cookies)
            }

            override fun loadForRequest(url: HttpUrl): List<Cookie> {
                val host = url.host
                val cookies = cookieStore[host] ?: mutableListOf()
                if (host.contains("youtube.com") || host.contains("google.com")) {
                    val hasSocs = cookies.any { it.name.equalsIgnoreCase("SOCS") }
                    if (!hasSocs) {
                        Cookie.parse(url, "SOCS=CAI")?.let { cookies.add(it) }
                    }
                }
                return cookies
            }
        })
        .build()

    companion object {
        val instance: SkyMusicDownloader by lazy { SkyMusicDownloader() }

        private const val USER_AGENT =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 " +
                "(KHTML, like Gecko) Chrome/121.0.0.0 Safari/537.36"
    }

    override fun execute(request: org.schabi.newpipe.extractor.downloader.Request): Response {
        val httpMethod = request.httpMethod() ?: "GET"
        val dataToSend = request.dataToSend()

        val requestBody: RequestBody? = when {
            dataToSend != null -> RequestBody.create(null, dataToSend)
            httpMethod.equalsIgnoreCase("POST") -> RequestBody.create(null, ByteArray(0))
            else -> null
        }

        val builder = Request.Builder()
            .url(request.url())
            .method(httpMethod, requestBody)

        var hasUserAgent = false
        var hasAcceptLanguage = false

        request.headers()?.forEach { (key, values) ->
            if (key.equalsIgnoreCase("User-Agent")) hasUserAgent = true
            if (key.equalsIgnoreCase("Accept-Language")) hasAcceptLanguage = true
            builder.removeHeader(key)
            for (value in values) {
                builder.addHeader(key, value)
            }
        }

        if (!hasUserAgent) {
            builder.header("User-Agent", USER_AGENT)
        }
        if (!hasAcceptLanguage) {
            builder.header("Accept-Language", "en-US,en;q=0.9")
        }

        val response = client.newCall(builder.build()).execute()
        val responseBody = response.body?.string() ?: ""

        return Response(
            response.code,
            response.message,
            response.headers.toMultimap(),
            responseBody,
            response.request.url.toString()
        )
    }

    private fun String.equalsIgnoreCase(other: String): Boolean =
        this.equals(other, ignoreCase = true)
}
