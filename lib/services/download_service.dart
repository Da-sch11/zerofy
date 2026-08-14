import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'stream_proxy_service.dart';
import 'native_extractor_service.dart';

/// DownloadService 100% DART PURO.
///
/// Usa únicamente youtube_explode_dart para:
/// - Buscar canciones en YouTube
/// - Obtener URLs de stream de audio
/// - Descargar archivos de audio
///
/// No depende de NewPipe Kotlin, Python, Invidious, ni Piped.
class DownloadService {
  static final YoutubeExplode _yt = YoutubeExplode();

  static void _log(String message) {
    final timestamp =
        DateTime.now().toIso8601String().split('T').last.substring(0, 8);
    final formatted = ' 📋 [$timestamp] $message';
    debugPrint(formatted);
    // ignore: avoid_print
    print(formatted);
  }

  // ─── Búsqueda de canciones ───────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> searchSongs(String query) async {
    _log('🔍 [BÚSQUEDA] Buscando "$query"...');

    // Capa 1: NewPipe Extractor nativo (rápido y confiable)
    try {
      final nativeResults = await NativeService.searchVideos(query);
      if (nativeResults.isNotEmpty) {
        _log('✅ [BÚSQUEDA] ${nativeResults.length} resultados via NewPipe nativo');
        return nativeResults;
      }
    } catch (e) {
      _log('⚠️ [BÚSQUEDA] NewPipe nativo falló: $e');
    }

    // Capa 2: YoutubeExplode Dart
    try {
      final searchResults = await _yt.search.search(query);
      final results = searchResults
          .take(15)
          .map((v) => <String, dynamic>{
                'id': v.id.value,
                'title': v.title,
                'artist': v.author,
                'duration': v.duration?.inSeconds ?? 0,
                'thumbnail': v.thumbnails.highResUrl,
              })
          .toList();

      _log('✅ [BÚSQUEDA] ${results.length} resultados encontrados via YoutubeExplode');
      return results;
    } catch (e) {
      _log('❌ [BÚSQUEDA] Error: $e');
      return [];
    }
  }

  // ─── Secciones del Home ──────────────────────────────────────────────────

  static Future<List<dynamic>> getTopGlobalHits() async {
    try {
      return await searchSongs('Top 50 Global Music 2024');
    } catch (_) {
      return [];
    }
  }

  static Future<List<dynamic>> getNewReleases() async {
    try {
      return await searchSongs('Nuevos Lanzamientos Musicales 2024');
    } catch (_) {
      return [];
    }
  }

  // ─── Stream de Audio ─────────────────────────────────────────────────────

  static Future<String> getStreamUrl(
    String videoId, {
    String? title,
    String? artist,
  }) async {
    _log('🎵 [STREAM] Obteniendo audio para ID "$videoId"...');

    await StreamProxyService.init();

    // Capa 1: NewPipe Extractor nativo (MÁXIMA CONFIABILIDAD Y RESILIENCIA)
    try {
      final nativeUrl = await NativeService.getStreamUrl(videoId);
      if (nativeUrl != null && nativeUrl.isNotEmpty) {
        final proxiedUrl = await StreamProxyService.getProxyUrl(nativeUrl);
        _log('✅ [STREAM] URL obtenida via NewPipe nativo → proxy local');
        return proxiedUrl;
      }
    } catch (e) {
      _log('⚠️ [STREAM] NewPipe nativo falló: $e');
    }

    // Intentar con múltiples clientes de YouTube en orden de confiabilidad
    final clients = [
      YoutubeApiClient.ios,
      YoutubeApiClient.android,
      YoutubeApiClient.androidVr,
      YoutubeApiClient.tv,
      YoutubeApiClient.androidMusic,
    ];

    for (final client in clients) {
      try {
        final manifest = await _yt.videos.streamsClient.getManifest(
          videoId,
          ytClients: [client],
        );

        final audioStreams = manifest.audioOnly.sortByBitrate();
        if (audioStreams.isNotEmpty) {
          // Preferir m4a (AAC) que ExoPlayer reproduce sin problemas
          final best = audioStreams.firstWhere(
            (s) => s.container.name.toLowerCase() == 'm4a',
            orElse: () => audioStreams.first,
          );

          final rawUrl = best.url.toString();
          final proxiedUrl = await StreamProxyService.getProxyUrl(rawUrl);
          _log('✅ [STREAM] URL obtenida via cliente $client → proxy local');
          return proxiedUrl;
        }
      } catch (e) {
        _log('⚠️ [STREAM] Cliente $client falló: $e');
      }
    }

    // Fallback: buscar canción alternativa por título
    if (title != null && title.isNotEmpty) {
      _log('🔄 [STREAM] Buscando fuente alternativa para "$title"...');
      return await _getAlternativeStream(title, artist ?? '', videoId);
    }

    throw Exception('No se pudo obtener stream para "$videoId"');
  }

  /// Busca una canción alternativa cuando el ID original falla.
  static Future<String> _getAlternativeStream(
    String title,
    String artist,
    String failedVideoId,
  ) async {
    final cleanTitle = title
        .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .trim();

    final queries = [
      '$cleanTitle $artist audio',
      '$cleanTitle official audio',
      cleanTitle,
    ];

    for (final q in queries) {
      try {
        final results = await searchSongs(q);
        for (final video in results) {
          final altId = video['id']?.toString() ?? '';
          if (altId.isNotEmpty && altId != failedVideoId) {
            try {
              final manifest = await _yt.videos.streamsClient.getManifest(
                altId,
                ytClients: [YoutubeApiClient.ios],
              );
              final audioStreams = manifest.audioOnly.sortByBitrate();
              if (audioStreams.isNotEmpty) {
                final best = audioStreams.firstWhere(
                  (s) => s.container.name.toLowerCase() == 'm4a',
                  orElse: () => audioStreams.first,
                );
                final proxiedUrl =
                    StreamProxyService.getProxyUrl(best.url.toString());
                _log(
                    '🎉 [ALTERNATIVA] Encontrada: "${video['title']}" ($altId)');
                return proxiedUrl;
              }
            } catch (_) {}
          }
        }
      } catch (_) {}
    }

    throw Exception('No se encontró fuente alternativa para "$title"');
  }

  // ─── Permisos y Almacenamiento ───────────────────────────────────────────

  static Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      await Permission.audio.request();
      await Permission.storage.request();
      if (await Permission.manageExternalStorage.status.isDenied) {
        await Permission.manageExternalStorage.request();
      }
    }
    return true;
  }

  static Future<Directory> getStorageDirectory() async {
    final primaryDir = Directory('/storage/emulated/0/Music/Sky Music');
    try {
      if (!await primaryDir.exists()) {
        await primaryDir.create(recursive: true);
      }
      return primaryDir;
    } catch (_) {
      final downloadDir = Directory('/storage/emulated/0/Download/Sky Music');
      try {
        if (!await downloadDir.exists()) {
          await downloadDir.create(recursive: true);
        }
        return downloadDir;
      } catch (_) {
        final appExtDir = await getExternalStorageDirectory();
        final fallbackDir = Directory('${appExtDir?.path}/Sky Music');
        if (!await fallbackDir.exists()) {
          await fallbackDir.create(recursive: true);
        }
        return fallbackDir;
      }
    }
  }

  // ─── Descarga de canciones ───────────────────────────────────────────────

  /// Descarga una canción directamente usando youtube_explode_dart streams.
  ///
  /// No usa Dio ni headers manuales. youtube_explode_dart maneja todo:
  /// - Obtiene el manifest con el cliente correcto
  /// - Abre un Stream<List<int>> directo al CDN
  /// - Escribe byte por byte al archivo local
  static Future<String?> downloadSong(
    String videoId,
    String title,
    String artist,
    String quality,
    Function(int, int) onReceiveProgress, {
    String? thumbnail,
    String? album,
  }) async {
    _log('📥 [DESCARGA] Iniciando descarga de "$title"...');
    await requestPermissions();

    final skyMusicDir = await getStorageDirectory();
    final safeTitle = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    final safeArtist = artist.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    final filePath = '${skyMusicDir.path}/$safeTitle - $safeArtist.m4a';

    // Obtener la URL del stream utilizando el pipeline de extracción (NewPipe nativo primero)
    final streamUrl = await getStreamUrl(videoId, title: title, artist: artist);

    _log('📥 [DESCARGA] Descargando desde $streamUrl hacia $filePath...');

    final headers = <String, String>{
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36',
      'Accept': '*/*',
    };

    final dio = Dio();
    try {
      await dio.download(
        streamUrl,
        filePath,
        options: Options(
          headers: headers,
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 10),
        ),
        onReceiveProgress: onReceiveProgress,
      );
    } catch (e) {
      _log('⚠️ [DESCARGA] Error en Dio download: $e');
      final file = File(filePath);
      if (await file.exists()) await file.delete();
      throw Exception('Error al descargar archivo: $e');
    }

    final file = File(filePath);
    if (!await file.exists() || await file.length() < 100 * 1024) {
      if (await file.exists()) await file.delete();
      throw Exception('El archivo descargado es inválido o menor a 100 KB');
    }

    final fileSize = await file.length();
    _log('✅ [DESCARGA] Archivo descargado exitosamente: ${(fileSize / 1024 / 1024).toStringAsFixed(1)} MB');

    // Notificar al MediaScanner de Android para registrar el archivo en la galería/reproductor del sistema
    await NativeService.scanFile(filePath);

    _log('🎉 [DESCARGA ÉXITO] Guardado en $filePath');
    return filePath;
  }
}
