import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../services/audio_manager.dart';
import '../services/download_provider.dart';
import '../services/playlist_provider.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with TickerProviderStateMixin {
  late AnimationController _discController;
  bool _showVolumeSlider = false;

  @override
  void initState() {
    super.initState();
    _discController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );

    // Arrancar el disco si ya estaba sonando
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final audioManager = context.read<AudioManager>();
      if (audioManager.isPlaying) {
        _discController.repeat();
      }
    });
  }

  @override
  void dispose() {
    _discController.dispose();
    super.dispose();
  }

  void _showEqualizer(AudioManager manager) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _EqualizerSheet(manager: manager),
    );
  }

  void _showDownloadOptions(BuildContext context, Map<String, dynamic> song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111122),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Descargar "${song['title']}"',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.high_quality, color: Colors.blueAccent),
                  title: const Text('Alta Calidad (320 kbps)', style: TextStyle(color: Colors.white)),
                  subtitle: const Text('Mejor sonido mp3', style: TextStyle(color: Colors.white54)),
                  onTap: () {
                    Navigator.pop(context);
                    context.read<DownloadProvider>().startDownload(song, 'high');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.audiotrack, color: Colors.white70),
                  title: const Text('Calidad Media (128 kbps)', style: TextStyle(color: Colors.white)),
                  subtitle: const Text('Menor tamaño de archivo', style: TextStyle(color: Colors.white54)),
                  onTap: () {
                    Navigator.pop(context);
                    context.read<DownloadProvider>().startDownload(song, 'medium');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final audioManager = context.watch<AudioManager>();
    final song = audioManager.currentSong;
    final title = audioManager.displayTitle;
    final artist = audioManager.displayArtist;
    final thumbnail = audioManager.displayThumbnail;
    final streamSong = audioManager.currentStreamSong;

    if (song == null && title == 'Sin reproducción') {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, elevation: 0),
        body: const Center(
          child: Text('No hay canción seleccionada', style: TextStyle(color: Colors.white54)),
        ),
      );
    }

    // Manejar animación del disco con el estado global
    if (audioManager.isPlaying && !_discController.isAnimating) {
      _discController.repeat();
    } else if (!audioManager.isPlaying && _discController.isAnimating) {
      _discController.stop();
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Fondo Glassmorphism
          SizedBox(
            width: double.infinity,
            height: double.infinity,
            child: song != null
                ? QueryArtworkWidget(
                    id: song.id,
                    type: ArtworkType.AUDIO,
                    artworkFit: BoxFit.cover,
                    artworkWidth: double.infinity,
                    artworkHeight: double.infinity,
                    nullArtworkWidget: _buildGradientBackground(),
                  )
                : (thumbnail != null && thumbnail.isNotEmpty
                    ? Image.network(thumbnail, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _buildGradientBackground())
                    : _buildGradientBackground()),
          ),
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
            child: Container(color: Colors.black.withValues(alpha: 0.6)),
          ),

          SafeArea(
            child: Column(
              children: [
                _buildAppBar(context, audioManager),
                _buildDisc(song, thumbnail),
                const SizedBox(height: 16),
                _buildSongInfo(context, audioManager, song, title, artist, streamSong),
                const SizedBox(height: 16),
                _buildProgressBar(audioManager),
                const SizedBox(height: 10),
                _buildControls(audioManager),
              ],
            ),
          ),

          // Control de volumen flotante
          if (_showVolumeSlider)
            Positioned(
              right: 20,
              top: 100,
              child: _buildVolumeSlider(audioManager),
            ),
        ],
      ),
    );
  }

  Widget _buildGradientBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0D0D2B), Color(0xFF000000)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, AudioManager manager) {
    final isPlaylist = manager.currentPlaylist.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          Column(
            children: [
              const Text("REPRODUCIENDO", style: TextStyle(color: Colors.white38, fontSize: 10, letterSpacing: 1)),
              Text(
                isPlaylist
                    ? "Canción ${manager.currentIndex + 1}/${manager.currentPlaylist.length}"
                    : "Modo Streaming / Individual",
                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                icon: Icon(_showVolumeSlider ? Icons.volume_up : Icons.volume_down, color: Colors.white70),
                onPressed: () => setState(() => _showVolumeSlider = !_showVolumeSlider),
              ),
              IconButton(
                icon: const Icon(Icons.equalizer_rounded, color: Colors.blueAccent, size: 28),
                tooltip: "Ecualizador",
                onPressed: manager.audioSessionId != null ? () => _showEqualizer(manager) : null,
              ),
            ],
          )
        ],
      ),
    );
  }

  Widget _buildDisc(SongModel? song, String? thumbnail) {
    Widget artContent;
    if (song != null) {
      artContent = QueryArtworkWidget(
        id: song.id,
        type: ArtworkType.AUDIO,
        artworkWidth: 210,
        artworkHeight: 210,
        artworkFit: BoxFit.cover,
        size: 1000,
        quality: 100,
        nullArtworkWidget: Container(
          color: const Color(0xFF111130),
          child: const Icon(Icons.music_note, size: 80, color: Colors.blueAccent),
        ),
      );
    } else if (thumbnail != null && thumbnail.isNotEmpty) {
      artContent = Image.network(
        thumbnail,
        width: 210,
        height: 210,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          color: const Color(0xFF111130),
          child: const Icon(Icons.music_note, size: 80, color: Colors.blueAccent),
        ),
      );
    } else {
      artContent = Container(
        color: const Color(0xFF111130),
        child: const Icon(Icons.music_note, size: 80, color: Colors.blueAccent),
      );
    }

    return Expanded(
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.blueAccent.withValues(alpha: 0.25),
                    blurRadius: 30,
                    spreadRadius: 4,
                  ),
                ],
              ),
            ),
            RotationTransition(
              turns: _discController,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.4), width: 3),
                ),
                child: ClipOval(
                  child: RepaintBoundary(
                    child: artContent,
                  ),
                ),
              ),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black,
                border: Border.all(color: Colors.blueAccent, width: 2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongInfo(
    BuildContext context,
    AudioManager manager,
    SongModel? song,
    String title,
    String artist,
    Map<String, dynamic>? streamSong,
  ) {
    final playlistProvider = context.watch<PlaylistProvider>();

    final isFav = song != null ? playlistProvider.isFavorite(song.id) : false;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, color: Colors.white54),
                ),
              ],
            ),
          ),

          // Botón de Descarga si es una canción en Streaming / YouTube
          if (streamSong != null) ...[
            Consumer<DownloadProvider>(
              builder: (context, provider, child) {
                final videoId = streamSong['id'];
                final isDownloaded = provider.isDownloaded(title, artist);
                final downloadProgress = provider.getDownloadProgress(videoId);

                if (isDownloaded) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 28),
                  );
                } else if (downloadProgress != null) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        value: downloadProgress > 0 ? downloadProgress : null,
                        color: Colors.blueAccent,
                        strokeWidth: 3,
                      ),
                    ),
                  );
                } else {
                  return IconButton(
                    icon: const Icon(Icons.cloud_download_rounded, color: Colors.greenAccent, size: 30),
                    tooltip: 'Descargar Canción',
                    onPressed: () => _showDownloadOptions(context, streamSong),
                  );
                }
              },
            ),
          ],

          // Botón de Corazón / Favoritos
          if (song != null)
            IconButton(
              icon: Icon(
                isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: isFav ? const Color(0xFFE91E63) : Colors.white54,
                size: 28,
              ),
              onPressed: () {
                playlistProvider.toggleFavorite(song);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(AudioManager manager) {
    return StreamBuilder<Duration>(
      stream: manager.audioPlayer.positionStream,
      builder: (_, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final duration = manager.audioPlayer.duration ?? Duration.zero;
        final maxVal = duration.inSeconds.toDouble() > 0 ? duration.inSeconds.toDouble() : 1.0;
        final curVal = position.inSeconds.toDouble().clamp(0.0, maxVal);

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
                  activeTrackColor: Colors.blueAccent,
                  inactiveTrackColor: Colors.white12,
                  thumbColor: Colors.white,
                  overlayColor: Colors.blueAccent.withValues(alpha: 0.2),
                ),
                child: Slider(
                  min: 0,
                  max: maxVal,
                  value: curVal,
                  onChanged: (v) => manager.audioPlayer.seek(Duration(seconds: v.toInt())),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_formatDuration(position), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    Text(_formatDuration(duration), style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControls(AudioManager manager) {
    IconData loopIcon;
    switch (manager.loopMode) {
      case LoopMode.all: loopIcon = Icons.repeat; break;
      case LoopMode.one: loopIcon = Icons.repeat_one; break;
      default: loopIcon = Icons.repeat; break;
    }
    final loopColor = manager.loopMode == LoopMode.off ? Colors.white38 : Colors.blueAccent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            iconSize: 28,
            icon: Icon(Icons.shuffle_rounded, color: manager.isShuffled ? Colors.blueAccent : Colors.white38),
            onPressed: manager.toggleShuffle,
          ),
          IconButton(
            iconSize: 40,
            icon: const Icon(Icons.skip_previous_rounded, color: Colors.white),
            onPressed: manager.playPrevious,
          ),
          GestureDetector(
            onTap: () => manager.isPlaying ? manager.audioPlayer.pause() : manager.audioPlayer.play(),
            child: Container(
              height: 68,
              width: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Colors.blueAccent, Colors.cyanAccent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blueAccent.withValues(alpha: 0.5),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                manager.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 38,
                color: Colors.black,
              ),
            ),
          ),
          IconButton(
            iconSize: 40,
            icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
            onPressed: manager.playNext,
          ),
          IconButton(
            iconSize: 28,
            icon: Icon(loopIcon, color: loopColor),
            onPressed: manager.toggleLoop,
          ),
        ],
      ),
    );
  }

  Widget _buildVolumeSlider(AudioManager manager) {
    return StreamBuilder<double>(
      stream: manager.audioPlayer.volumeStream,
      builder: (context, snapshot) {
        final volume = snapshot.data ?? 1.0;
        return Container(
          height: 150,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.5)),
          ),
          child: RotatedBox(
            quarterTurns: 3,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                activeTrackColor: Colors.blueAccent,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
              ),
              child: Slider(
                value: volume,
                onChanged: manager.audioPlayer.setVolume,
              ),
            ),
          ),
        );
      }
    );
  }

  String _formatDuration(Duration? d) {
    if (d == null) return "0:00";
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    return "${d.inMinutes.remainder(60)}:${twoDigits(d.inSeconds.remainder(60))}";
  }
}

// ─── Ecualizador Bottom Sheet ─────────────────────────────────────────────────
class _EqualizerSheet extends StatelessWidget {
  final AudioManager manager;

  const _EqualizerSheet({required this.manager});

  String _hzLabel(int freq) {
    if (freq >= 1000) return "${(freq / 1000).toStringAsFixed(0)}kHz";
    return "${freq}Hz";
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioManager>(
      builder: (context, audioManager, child) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.85),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.3)),
              ),
              padding: const EdgeInsets.all(24),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Ecualizador',
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        TextButton(
                          onPressed: audioManager.resetEqualizer,
                          child: const Text('Resetear', style: TextStyle(color: Colors.blueAccent)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (audioManager.nativePresets.isNotEmpty) ...[
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Presets', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: audioManager.nativePresets.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            final preset = audioManager.nativePresets[i];
                            final isSelected = audioManager.selectedPreset == preset;
                            return ActionChip(
                              label: Text(preset),
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.black : Colors.white,
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              ),
                              backgroundColor: isSelected ? Colors.blueAccent : const Color(0xFF1A1A3A),
                              side: BorderSide(
                                color: isSelected ? Colors.blueAccent : Colors.blueAccent.withValues(alpha: 0.4),
                                width: isSelected ? 0 : 0.5,
                              ),
                              onPressed: () => audioManager.setPreset(preset),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Ajuste manual', style: TextStyle(color: Colors.white54, fontSize: 13)),
                    ),
                    const SizedBox(height: 12),
                    if (audioManager.bandFreqs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'El ecualizador se activa al reproducir una canción.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    else
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: List.generate(audioManager.bandLevels.length, (i) {
                          return _buildBandSlider(
                            context,
                            audioManager,
                            i < audioManager.bandFreqs.length ? _hzLabel(audioManager.bandFreqs[i]) : "${i + 1}",
                            audioManager.bandLevels[i],
                            i,
                          );
                        }),
                      ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBandSlider(BuildContext context, AudioManager audioManager, String label, int value, int index) {
    final normalized = (value - audioManager.minBandLevel) / (audioManager.maxBandLevel - audioManager.minBandLevel);
    return Column(
      children: [
        Text(
          "${value > 0 ? '+' : ''}${(value / 100).toStringAsFixed(1)}dB",
          style: TextStyle(
            color: value >= 0 ? Colors.blueAccent : Colors.pinkAccent,
            fontSize: 9,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 160,
          child: RotatedBox(
            quarterTurns: 3,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 6,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
                activeTrackColor: value >= 0 ? Colors.blueAccent : Colors.pinkAccent,
                inactiveTrackColor: Colors.white12,
                thumbColor: Colors.white,
              ),
              child: Slider(
                value: normalized,
                onChanged: (v) {
                  final newVal = (v * (audioManager.maxBandLevel - audioManager.minBandLevel) + audioManager.minBandLevel).toInt();
                  audioManager.setBandLevel(index, newVal);
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
      ],
    );
  }
}
