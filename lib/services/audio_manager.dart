import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:equalizer_flutter/equalizer_flutter.dart';
import 'download_service.dart';
import 'stream_proxy_service.dart';

class AudioManager extends ChangeNotifier {
  final AudioPlayer audioPlayer = AudioPlayer();
  List<SongModel> _currentPlaylist = [];
  bool _isShuffled = false;
  LoopMode _loopMode = LoopMode.off;
  int _currentIndex = 0;
  bool _isRecovering = false;

  // Ecualizador state
  int? audioSessionId;
  List<int> bandLevels = [];
  List<int> bandFreqs = [];
  int minBandLevel = -1500;
  int maxBandLevel = 1500;
  List<String> nativePresets = [];
  String? selectedPreset;

  AudioManager() {
    _listenToPlayerState();
    _listenToSequenceState();
  }

  void _listenToPlayerState() {
    audioPlayer.playerStateStream.listen((state) {
      if (state.processingState == ProcessingState.ready &&
          audioPlayer.androidAudioSessionId != null &&
          audioSessionId != audioPlayer.androidAudioSessionId) {
        _initEqualizer();
      }
      notifyListeners();
    });

    audioPlayer.playbackEventStream.listen(
      (event) {},
      onError: (Object e, StackTrace stackTrace) async {
        debugPrint(' ❌ [AUDIO] ExoPlayer error: $e');

        // Auto-recuperación para streams de YouTube
        if (!_isRecovering && _currentStreamSong != null && _customTitle != null) {
          _isRecovering = true;
          debugPrint('🔄 [AUTO-RECOVERY] Reintentando...');
          try {
            final failedId = _currentStreamSong!['id']?.toString() ?? '';
            final title = _customTitle!;
            final artist = _customArtist ?? '';

            // Obtener nueva URL proxiada
            final newUrl = await DownloadService.getStreamUrl(
              failedId,
              title: title,
              artist: artist,
            );

            final source = AudioSource.uri(
              Uri.parse(newUrl),
              tag: MediaItem(
                id: failedId,
                title: title,
                artist: artist,
                artUri: _customThumbnail != null
                    ? Uri.parse(_customThumbnail!)
                    : null,
              ),
            );

            await audioPlayer.setAudioSource(source);
            await audioPlayer.play();
            debugPrint('🎉 [AUTO-RECOVERY] Éxito');
          } catch (recErr) {
            debugPrint('⚠️ [AUTO-RECOVERY] Falló: $recErr');
          } finally {
            _isRecovering = false;
          }
        }
      },
    );
  }

  String? _lastPlayedTitle;
  String? _lastPlayedArtist;
  String? _lastPlayedThumbnail;
  int? _lastPlayedAlbumId;
  int? _lastPlayedAudioId;
  String? _customTitle;
  String? _customArtist;
  String? _customThumbnail;
  Map<String, dynamic>? _currentStreamSong;

  void _updateLastPlayed({
    required String title,
    required String artist,
    String? thumbnail,
    int? albumId,
    int? audioId,
  }) {
    _lastPlayedTitle = title;
    _lastPlayedArtist = artist;
    _lastPlayedThumbnail = thumbnail;
    _lastPlayedAlbumId = albumId;
    _lastPlayedAudioId = audioId;
  }

  void _listenToSequenceState() {
    audioPlayer.currentIndexStream.listen((index) {
      if (index != null && index != _currentIndex) {
        _currentIndex = index;
        if (currentSong != null) {
          _updateLastPlayed(
            title: currentSong!.title,
            artist: currentSong!.artist ?? 'Artista desconocido',
            albumId: currentSong!.albumId,
            audioId: currentSong!.id,
          );
        }
        notifyListeners();
      }
    });
  }

  List<SongModel> get currentPlaylist => _currentPlaylist;
  SongModel? get currentSong => _currentPlaylist.isNotEmpty && _currentIndex < _currentPlaylist.length ? _currentPlaylist[_currentIndex] : null;
  bool get isPlaying => audioPlayer.playing;
  bool get isShuffled => _isShuffled;
  LoopMode get loopMode => _loopMode;
  int get currentIndex => _currentIndex;

  // Display metadata getters
  String get displayTitle {
    if (currentSong != null) return currentSong!.title;
    if (_customTitle != null && _customTitle!.isNotEmpty) return _customTitle!;
    if (_lastPlayedTitle != null && _lastPlayedTitle!.isNotEmpty) return _lastPlayedTitle!;
    return 'Sin reproducción';
  }

  String get displayArtist {
    if (currentSong != null) return currentSong!.artist ?? 'Artista desconocido';
    if (_customArtist != null && _customArtist!.isNotEmpty) return _customArtist!;
    if (_lastPlayedArtist != null && _lastPlayedArtist!.isNotEmpty) return _lastPlayedArtist!;
    return 'Selecciona una canción';
  }

  String? get displayThumbnail => currentSong != null ? null : (_customThumbnail ?? _lastPlayedThumbnail);
  int? get displayAlbumId => currentSong?.albumId ?? _lastPlayedAlbumId;
  int? get displayAudioId => currentSong?.id ?? _lastPlayedAudioId;
  bool get isLastPlayedState => currentSong == null && _customTitle == null && _lastPlayedTitle != null;
  Map<String, dynamic>? get currentStreamSong => _currentStreamSong;

  /// Reproduce una lista de canciones locales del dispositivo.
  Future<void> loadPlaylist(List<SongModel> songs, int initialIndex) async {
    _currentPlaylist = songs;
    _currentIndex = initialIndex;
    _customTitle = null;
    _customArtist = null;
    _customThumbnail = null;
    _currentStreamSong = null;

    final targetSong = songs[initialIndex];
    _updateLastPlayed(
      title: targetSong.title,
      artist: targetSong.artist ?? 'Artista desconocido',
      albumId: targetSong.albumId,
      audioId: targetSong.id,
    );

    final audioSources = songs.map((song) {
      return AudioSource.uri(
        Uri.parse(song.uri!),
        tag: MediaItem(
          id: song.id.toString(),
          album: song.album ?? 'Desconocido',
          title: song.title,
          artist: song.artist ?? 'Artista desconocido',
          artUri: Uri.parse('content://media/external/audio/albumart/${song.albumId}'),
        ),
      );
    }).toList();

    final playlist = ConcatenatingAudioSource(children: audioSources);

    try {
      await audioPlayer.setAudioSource(playlist, initialIndex: initialIndex, initialPosition: Duration.zero);
      await audioPlayer.play();
    } catch (e) {
      debugPrint("Error loading playlist: $e");
    }
    notifyListeners();
  }

  /// Reproduce un stream de YouTube.
  ///
  /// La URL ya viene proxiada (http://127.0.0.1:PORT/play?url=...).
  /// ExoPlayer la reproduce directamente sin headers especiales.
  Future<void> playStreamUrl({
    required String videoId,
    required String streamUrl,
    required String title,
    required String artist,
    String? thumbnail,
  }) async {
    _currentPlaylist = [];
    _currentIndex = 0;
    _customTitle = title;
    _customArtist = artist;
    _customThumbnail = thumbnail;
    _currentStreamSong = {
      'id': videoId,
      'title': title,
      'artist': artist,
      'thumbnail': thumbnail ?? '',
    };

    _updateLastPlayed(
      title: title,
      artist: artist,
      thumbnail: thumbnail,
    );

    // Asegurar que la URL esté proxiada por StreamProxyService
    final String finalUrl = await StreamProxyService.getProxyUrl(streamUrl);

    final source = AudioSource.uri(
      Uri.parse(finalUrl),
      tag: MediaItem(
        id: videoId,
        title: title,
        artist: artist,
        artUri: thumbnail != null && thumbnail.isNotEmpty
            ? Uri.parse(thumbnail)
            : null,
      ),
    );

    try {
      await audioPlayer.setAudioSource(source);
      await audioPlayer.play();
    } catch (e) {
      debugPrint("❌ [PLAY STREAM] Error reproduciendo stream: $e");
      rethrow;
    }
    notifyListeners();
  }

  /// Reproduce un archivo local descargado.
  Future<void> playLocalFile({
    required String filePath,
    required String title,
    required String artist,
  }) async {
    _currentPlaylist = [];
    _currentIndex = 0;
    _customTitle = title;
    _customArtist = artist;
    _customThumbnail = null;
    _currentStreamSong = null;

    // Validar que el archivo existe antes de intentar reproducir
    final file = File(filePath);
    if (!await file.exists()) {
      debugPrint("❌ [PLAY LOCAL] Archivo no existe: $filePath");
      return;
    }

    final fileSize = await file.length();
    if (fileSize < 10 * 1024) {
      debugPrint("❌ [PLAY LOCAL] Archivo corrupto ($fileSize bytes): $filePath");
      return;
    }

    _updateLastPlayed(
      title: title,
      artist: artist,
    );

    final source = AudioSource.uri(
      Uri.file(filePath),
      tag: MediaItem(
        id: filePath,
        title: title,
        artist: artist,
      ),
    );

    try {
      await audioPlayer.setAudioSource(source);
      await audioPlayer.play();
    } catch (e) {
      debugPrint("Error playing local file: $e");
    }
    notifyListeners();
  }

  void toggleShuffle() {
    _isShuffled = !_isShuffled;
    audioPlayer.setShuffleModeEnabled(_isShuffled);
    if (_isShuffled) {
      audioPlayer.shuffle();
    }
    notifyListeners();
  }

  void toggleLoop() {
    switch (_loopMode) {
      case LoopMode.off:
        _loopMode = LoopMode.all;
        break;
      case LoopMode.all:
        _loopMode = LoopMode.one;
        break;
      case LoopMode.one:
        _loopMode = LoopMode.off;
        break;
    }
    audioPlayer.setLoopMode(_loopMode);
    notifyListeners();
  }

  Future<void> playNext() async {
    if (audioPlayer.hasNext) {
      await audioPlayer.seekToNext();
    } else if (_currentPlaylist.isNotEmpty) {
      await audioPlayer.seek(Duration.zero, index: 0);
    }
  }

  Future<void> playPrevious() async {
    if (audioPlayer.hasPrevious) {
      await audioPlayer.seekToPrevious();
    } else if (_currentPlaylist.isNotEmpty) {
      await audioPlayer.seek(Duration.zero, index: _currentPlaylist.length - 1);
    }
  }

  Future<void> _initEqualizer() async {
    try {
      final sessionId = audioPlayer.androidAudioSessionId;
      if (sessionId == null) return;
      audioSessionId = sessionId;

      await EqualizerFlutter.init(sessionId);
      await EqualizerFlutter.setEnabled(true);

      final range = await EqualizerFlutter.getBandLevelRange();
      minBandLevel = range.first;
      maxBandLevel = range.last;

      final freqs = await EqualizerFlutter.getCenterBandFreqs();
      final List<int> levels = [];
      for (int i = 0; i < freqs.length; i++) {
        levels.add(await EqualizerFlutter.getBandLevel(i));
      }

      final presets = await EqualizerFlutter.getPresetNames();

      bandFreqs = freqs.map((f) => (f / 1000).round()).toList();
      bandLevels = levels;
      nativePresets = presets;

      notifyListeners();
    } catch (e) {
      debugPrint("Error init equalizer: $e");
    }
  }

  Future<void> setBandLevel(int index, int value) async {
    bandLevels[index] = value;
    selectedPreset = null;
    notifyListeners();
    try {
      await EqualizerFlutter.setBandLevel(index, value);
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> setPreset(String preset) async {
    selectedPreset = preset;
    notifyListeners();
    try {
      await EqualizerFlutter.setPreset(preset);
      for (int i = 0; i < bandLevels.length; i++) {
        final level = await EqualizerFlutter.getBandLevel(i);
        bandLevels[i] = level;
      }
      notifyListeners();
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  Future<void> resetEqualizer() async {
    selectedPreset = null;
    for (int i = 0; i < bandLevels.length; i++) {
      bandLevels[i] = 0;
      await EqualizerFlutter.setBandLevel(i, 0);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    audioPlayer.dispose();
    EqualizerFlutter.release();
    super.dispose();
  }
}
