import 'dart:math';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:equalizer_flutter/equalizer_flutter.dart';

class AudioManager extends ChangeNotifier {
  final AudioPlayer audioPlayer = AudioPlayer();
  List<SongModel> _currentPlaylist = [];
  bool _isShuffled = false;
  LoopMode _loopMode = LoopMode.off;
  int _currentIndex = 0;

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
  }

  void _listenToSequenceState() {
    audioPlayer.currentIndexStream.listen((index) {
      if (index != null && index != _currentIndex) {
        _currentIndex = index;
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

  Future<void> loadPlaylist(List<SongModel> songs, int initialIndex) async {
    _currentPlaylist = songs;
    _currentIndex = initialIndex;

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
      // Si está en loop o queremos volver al inicio de la lista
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
