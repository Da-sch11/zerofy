import 'dart:io';
import 'package:flutter/material.dart';
import 'download_service.dart';

class DownloadProvider extends ChangeNotifier {
  // Mapa de descargas activas: videoId -> progreso (0.0 a 1.0)
  final Map<String, double> _activeDownloads = {};
  
  // Lista de nombres de archivos de canciones ya descargadas
  final Set<String> _downloadedFileNames = {};

  // Estado de notificaciones para la campanita
  bool _hasNewCompletedDownload = false;
  int _unreadDownloadsCount = 0;

  Map<String, double> get activeDownloads => _activeDownloads;
  Set<String> get downloadedFileNames => _downloadedFileNames;
  bool get hasNewCompletedDownload => _hasNewCompletedDownload;
  int get unreadDownloadsCount => _unreadDownloadsCount;

  void clearNotifications() {
    _hasNewCompletedDownload = false;
    _unreadDownloadsCount = 0;
    notifyListeners();
  }

  DownloadProvider() {
    _loadDownloadedFiles();
  }

  /// Escanea las carpetas locales para saber qué canciones ya están descargadas
  Future<void> _loadDownloadedFiles() async {
    await DownloadService.requestPermissions();
    _downloadedFileNames.clear();

    final directoriesToScan = [
      Directory('/storage/emulated/0/Music/Sky Music'),
      Directory('/storage/emulated/0/Download/Sky Music'),
    ];

    for (final dir in directoriesToScan) {
      if (await dir.exists()) {
        try {
          final files = dir.listSync();
          for (var file in files) {
            if (file is File && (file.path.endsWith('.mp3') || file.path.endsWith('.m4a') || file.path.endsWith('.webm'))) {
              _downloadedFileNames.add(file.path.split('/').last);
            }
          }
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  /// Recarga la lista manualmente
  Future<void> refreshDownloads() async {
    await _loadDownloadedFiles();
  }

  /// Verifica si una canción ya está descargada
  bool isDownloaded(String title, String artist) {
    final safeTitle = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    final safeArtist = artist.replaceAll(RegExp(r'[\\/:*?"<>|]'), '');
    for (final ext in ['.mp3', '.m4a', '.webm']) {
      final fileName = '$safeTitle - $safeArtist$ext';
      if (_downloadedFileNames.contains(fileName)) return true;
    }
    return false;
  }

  /// Retorna el progreso de una canción en descarga
  double? getDownloadProgress(String videoId) {
    return _activeDownloads[videoId];
  }

  /// Inicia la descarga de una canción
  Future<void> startDownload(Map<String, dynamic> song, String quality) async {
    final videoId = song['id'];
    final title = song['title'];
    final artist = song['artist'] ?? 'Desconocido';

    // Marcar como iniciada
    _activeDownloads[videoId] = 0.0;
    notifyListeners();

    final thumbnail = song['thumbnail'];
    final album = song['album'];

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
        thumbnail: thumbnail,
        album: album,
      );

      _activeDownloads.remove(videoId);
      
      if (savedPath != null) {
        _downloadedFileNames.add(savedPath.split('/').last);
        _hasNewCompletedDownload = true;
        _unreadDownloadsCount++;
      }
      
      notifyListeners();
    } catch (e) {
      _activeDownloads.remove(videoId);
      notifyListeners();
      throw Exception('Error en descarga: $e');
    }
  }
}
