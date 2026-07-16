import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'download_service.dart';

class DownloadProvider extends ChangeNotifier {
  // Mapa de descargas activas: videoId -> progreso (0.0 a 1.0)
  final Map<String, double> _activeDownloads = {};
  
  // Lista de nombres de archivos de canciones ya descargadas
  final Set<String> _downloadedFileNames = {};

  Map<String, double> get activeDownloads => _activeDownloads;
  Set<String> get downloadedFileNames => _downloadedFileNames;

  DownloadProvider() {
    _loadDownloadedFiles();
  }

  /// Escanea la carpeta local para saber qué canciones ya están descargadas
  Future<void> _loadDownloadedFiles() async {
    final hasPermission = await DownloadService.requestPermissions();
    if (!hasPermission) return;

    final skyMusicDir = Directory('/storage/emulated/0/Music/Sky Music');
    if (await skyMusicDir.exists()) {
      final files = skyMusicDir.listSync();
      _downloadedFileNames.clear();
      for (var file in files) {
        if (file is File && file.path.endsWith('.mp3')) {
          _downloadedFileNames.add(file.path.split('/').last);
        }
      }
      notifyListeners();
    }
  }

  /// Recarga la lista manualmente (útil si se descarga algo o se borra externamente)
  Future<void> refreshDownloads() async {
    await _loadDownloadedFiles();
  }

  /// Normaliza el título y artista tal como lo hace el DownloadService para verificar si existe
  bool isDownloaded(String title, String artist) {
    final safeTitle = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    final safeArtist = artist.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    final fileName = '$safeTitle - $safeArtist.mp3';
    return _downloadedFileNames.contains(fileName);
  }

  /// Retorna el progreso de una canción. -1 significa error, null significa que no está descargando.
  double? getDownloadProgress(String videoId) {
    return _activeDownloads[videoId];
  }

  /// Inicia la descarga global de una canción
  Future<void> startDownload(Map<String, dynamic> song, String quality) async {
    final videoId = song['id'];
    final title = song['title'];
    final artist = song['artist'] ?? 'Desconocido';

    // Marcar como iniciada (progreso 0.0)
    _activeDownloads[videoId] = 0.0;
    notifyListeners();

    try {
      final savedPath = await DownloadService.downloadSong(
        videoId,
        title,
        artist,
        quality,
        (received, total) {
          if (total != -1) {
            _activeDownloads[videoId] = received / total;
            notifyListeners();
          }
        },
      );

      // Eliminamos de descargas activas porque ya terminó
      _activeDownloads.remove(videoId);
      
      // Añadir directamente a la lista de descargados si sabemos el nombre
      if (savedPath != null) {
        _downloadedFileNames.add(savedPath.split('/').last);
      }
      
      notifyListeners();
    } catch (e) {
      // Marcar con error
      _activeDownloads.remove(videoId);
      notifyListeners();
      // Relanzar el error por si la UI lo necesita atrapar momentáneamente
      throw Exception('Error en descarga: $e');
    }
  }
}
