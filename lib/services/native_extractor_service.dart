import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

/// Servicio de comunicación con NewPipe Extractor nativo en Android.
class NativeService {
  static const MethodChannel _channel =
      MethodChannel('com.example.skymusic/native');

  static void _log(String message) {
    final timestamp =
        DateTime.now().toIso8601String().split('T').last.substring(0, 8);
    final formatted = ' 📋 [$timestamp] $message';
    debugPrint(formatted);
    // ignore: avoid_print
    print(formatted);
  }

  /// Obtiene la URL de stream de audio directa desde NewPipe Extractor nativo.
  static Future<String?> getStreamUrl(String videoId) async {
    try {
      _log('🎵 [NEWPIPE] Extrayendo stream nativo para ID: $videoId...');
      final String? url = await _channel.invokeMethod<String>(
        'getStreamUrl',
        {'videoId': videoId},
      );
      if (url != null && url.isNotEmpty) {
        _log('✅ [NEWPIPE] Stream obtenido exitosamente para $videoId');
      }
      return url;
    } catch (e) {
      _log('❌ [NEWPIPE] Error extrayendo stream: $e');
      return null;
    }
  }

  /// Busca videos en YouTube usando NewPipe Extractor nativo.
  static Future<List<Map<String, dynamic>>> searchVideos(String query) async {
    try {
      _log('🔍 [NEWPIPE] Buscando "$query"...');
      final List<dynamic>? rawResults = await _channel.invokeMethod<List<dynamic>>(
        'searchVideos',
        {'query': query},
      );
      if (rawResults == null || rawResults.isEmpty) return [];
      final results = rawResults
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      _log('✅ [NEWPIPE] ${results.length} resultados encontrados para "$query"');
      return results;
    } catch (e) {
      _log('❌ [NEWPIPE] Error buscando: $e');
      return [];
    }
  }

  /// Notifica al MediaScanner de Android para que indexe un archivo descargado.
  static Future<void> scanFile(String path) async {
    try {
      await _channel.invokeMethod('scanFile', {'path': path});
    } catch (e) {
      debugPrint('⚠️ [MediaScanner] Error escaneando archivo: $e');
    }
  }
}
