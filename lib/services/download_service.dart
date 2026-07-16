import 'dart:io';
import 'package:dio/dio.dart';
import 'package:permission_handler/permission_handler.dart';

class DownloadService {
  // Cambia esta IP por la IP local de tu computadora en la red Wi-Fi si usas dispositivo físico.
  // Ej: 'http://192.168.1.100:8000'
  // Si usas el emulador de Android, 'http://10.0.2.2:8000' suele funcionar.
  static const String baseUrl = 'http://192.168.100.238:8000';
  static final Dio _dio = Dio();

  static Future<List<dynamic>> searchSongs(String query) async {
    try {
      final response = await _dio.post(
        '$baseUrl/search',
        data: {'query': query},
      );

      if (response.statusCode == 200) {
        return response.data['results'];
      } else {
        throw Exception('Error en la búsqueda: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error de conexión con el servidor de descargas: $e');
    }
  }

  static Future<String> getStreamUrl(String videoId) async {
    try {
      final response = await _dio.get('$baseUrl/stream/$videoId');
      if (response.statusCode == 200) {
        return response.data['stream_url'];
      } else {
        throw Exception('Error al obtener stream');
      }
    } catch (e) {
      throw Exception('Error de conexión: $e');
    }
  }

  static Future<bool> requestPermissions() async {
    if (Platform.isAndroid) {
      // Para Android 13+
      final audioStatus = await Permission.audio.request();
      if (audioStatus.isGranted) return true;

      // Para versiones anteriores de Android
      final storageStatus = await Permission.storage.request();
      return storageStatus.isGranted;
    }
    return true;
  }

  static Future<String?> downloadSong(
    String videoId,
    String title,
    String artist,
    String quality,
    Function(int, int) onReceiveProgress,
  ) async {
    final hasPermission = await requestPermissions();
    if (!hasPermission) {
      throw Exception('Permisos de almacenamiento denegados');
    }

    try {
      // Crear o asegurar que existe el directorio Sky Music en Music
      final skyMusicDir = Directory('/storage/emulated/0/Music/Sky Music');
      if (!await skyMusicDir.exists()) {
        await skyMusicDir.create(recursive: true);
      }

      // Nombre del archivo a guardar
      // Limpiamos los caracteres inválidos
      final safeTitle = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
      final safeArtist = artist.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
      final filePath = '${skyMusicDir.path}/$safeTitle - $safeArtist.mp3';

      final dio = Dio();
      final url = '$baseUrl/download/$videoId?quality=$quality';

      await dio.download(
        url,
        filePath,
        onReceiveProgress: onReceiveProgress,
      );

      return filePath;
    } catch (e) {
      throw Exception('Error en la descarga: $e');
    }
  }
}
