import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../services/audio_manager.dart';
import '../services/playlist_provider.dart';
import 'player_screen.dart';

class SongsScreen extends StatefulWidget {
  const SongsScreen({super.key});

  @override
  State<SongsScreen> createState() => _SongsScreenState();
}

class _SongsScreenState extends State<SongsScreen> {
  final OnAudioQuery _audioQuery = OnAudioQuery();
  bool _hasPermission = false;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  final Map<String, int> _alphabetIndices = {};
  final List<String> _alphabets = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("");

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    PermissionStatus status = await Permission.audio.status;
    if (!status.isGranted) {
      status = await Permission.audio.request();
    }

    if (!status.isGranted) {
      status = await Permission.storage.request();
    }

    if (status.isGranted) {
      setState(() {
        _hasPermission = true;
      });
    }
  }

  void _calculateAlphabetIndices(List<SongModel> songs) {
    _alphabetIndices.clear();

    for (int i = 0; i < songs.length; i++) {
      if (songs[i].title.isEmpty) continue;
      String firstLetter = songs[i].title[0].toUpperCase();
      if (_alphabets.contains(firstLetter) && !_alphabetIndices.containsKey(firstLetter)) {
        _alphabetIndices[firstLetter] = i;
      }
    }
  }

  void _scrollToLetter(String letter) {
    if (_alphabetIndices.containsKey(letter)) {
      int index = _alphabetIndices[letter]!;
      _scrollController.animateTo(
        index * 76.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  void _onAlphabetDrag(double dy, double maxHeight) {
    double itemHeight = maxHeight / _alphabets.length;
    int index = (dy / itemHeight).floor();
    if (index >= 0 && index < _alphabets.length) {
      _scrollToLetter(_alphabets[index]);
    }
  }

  String _formatDuration(int? durationMs) {
    if (durationMs == null || durationMs <= 0) return '--:--';
    final duration = Duration(milliseconds: durationMs);
    final minutes = duration.inMinutes;
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _showAddToPlaylistModal(BuildContext context, SongModel song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141426),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Consumer<PlaylistProvider>(
          builder: (context, provider, child) {
            final playlists = provider.playlists;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Agregar "${song.title}" a...', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 16),
                    if (playlists.isEmpty)
                      const Text('No tienes listas de reproducción. Crea una primero.', style: TextStyle(color: Colors.white54))
                    else
                      ...playlists.map((playlist) {
                        final inList = provider.isSongInPlaylist(playlist.id, song.id);
                        return ListTile(
                          leading: Icon(
                            inList ? Icons.check_circle_rounded : Icons.playlist_add_rounded,
                            color: inList ? Colors.greenAccent : const Color(0xFFE91E63),
                          ),
                          title: Text(playlist.name, style: const TextStyle(color: Colors.white)),
                          subtitle: Text('${playlist.songs.length} canciones', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          trailing: inList ? const Text('Agregada', style: TextStyle(color: Colors.greenAccent, fontSize: 12)) : null,
                          onTap: () {
                            if (inList) {
                              provider.removeSongFromPlaylist(playlist.id, song.id);
                            } else {
                              provider.addSongToPlaylist(playlist.id, song);
                            }
                            Navigator.pop(context);
                          },
                        );
                      }),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Canciones'),
        elevation: 0,
      ),
      body: !_hasPermission
          ? const Center(
              child: Text(
                'No hay permisos para leer las canciones',
                style: TextStyle(color: Colors.white70),
              ),
            )
          : FutureBuilder<List<SongModel>>(
              future: _audioQuery.querySongs(
                sortType: null,
                orderType: OrderType.ASC_OR_SMALLER,
                uriType: UriType.EXTERNAL,
                ignoreCase: true,
              ),
              builder: (context, item) {
                if (item.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (item.data == null || item.data!.isEmpty) {
                  return const Center(
                    child: Text(
                      'No se encontraron canciones',
                      style: TextStyle(color: Colors.white70),
                    ),
                  );
                }

                // Asegurar que estén en orden alfabético
                List<SongModel> allSongs = List.from(item.data!);
                allSongs.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

                // Filtrar según la búsqueda por título o artista
                List<SongModel> displaySongs = allSongs.where((song) {
                  final title = song.title.toLowerCase();
                  final artist = (song.artist ?? '').toLowerCase();
                  final q = _searchQuery.trim().toLowerCase();
                  return title.contains(q) || artist.contains(q);
                }).toList();

                _calculateAlphabetIndices(displaySongs);

                return SafeArea(
                  child: Column(
                    children: [
                      // Lista de canciones + Desplazador alfabético
                      Expanded(
                        child: Stack(
                          children: [
                            displaySongs.isEmpty
                                ? const Center(
                                    child: Text(
                                      'Sin resultados de búsqueda',
                                      style: TextStyle(color: Colors.white54, fontSize: 15),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: _scrollController,
                                    itemCount: displaySongs.length,
                                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                                    itemExtent: 76.0,
                                    itemBuilder: (context, index) {
                                      final song = displaySongs[index];

                                      return Consumer<AudioManager>(
                                        builder: (context, audioManager, child) {
                                          final isCurrentSong = audioManager.currentSong?.id == song.id;
                                          final isPlaying = isCurrentSong && audioManager.isPlaying;

                                          return Container(
                                            margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: isCurrentSong
                                                  ? Colors.blueAccent.withValues(alpha: 0.15)
                                                  : Colors.white.withValues(alpha: 0.04),
                                              borderRadius: BorderRadius.circular(16),
                                              border: Border.all(
                                                color: isCurrentSong
                                                    ? Colors.blueAccent.withValues(alpha: 0.6)
                                                    : Colors.white.withValues(alpha: 0.06),
                                                width: isCurrentSong ? 1.5 : 1,
                                              ),
                                              boxShadow: isCurrentSong
                                                  ? [
                                                      BoxShadow(
                                                        color: Colors.blueAccent.withValues(alpha: 0.2),
                                                        blurRadius: 8,
                                                        offset: const Offset(0, 2),
                                                      )
                                                    ]
                                                  : null,
                                            ),
                                            child: Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                borderRadius: BorderRadius.circular(16),
                                                onTap: () {
                                                  context.read<AudioManager>().loadPlaylist(displaySongs, index);
                                                  Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (context) => const PlayerScreen(),
                                                    ),
                                                  );
                                                },
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                                  child: Row(
                                                    children: [
                                                      // Arte del Álbum / Cover
                                                      ClipRRect(
                                                        borderRadius: BorderRadius.circular(12),
                                                        child: QueryArtworkWidget(
                                                          id: song.id,
                                                          type: ArtworkType.AUDIO,
                                                          artworkWidth: 48,
                                                          artworkHeight: 48,
                                                          nullArtworkWidget: Container(
                                                            width: 48,
                                                            height: 48,
                                                            decoration: BoxDecoration(
                                                              gradient: LinearGradient(
                                                                colors: isCurrentSong
                                                                    ? [Colors.blueAccent, Colors.purpleAccent]
                                                                    : [const Color(0xFF2B2D42), const Color(0xFF1A1B28)],
                                                                begin: Alignment.topLeft,
                                                                end: Alignment.bottomRight,
                                                              ),
                                                              borderRadius: BorderRadius.circular(12),
                                                            ),
                                                            child: Icon(
                                                              Icons.music_note_rounded,
                                                              color: isCurrentSong ? Colors.white : Colors.blueAccent,
                                                              size: 24,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),

                                                      // Detalles de Canción y Artista
                                                      Expanded(
                                                        child: Column(
                                                          mainAxisAlignment: MainAxisAlignment.center,
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Text(
                                                              song.title,
                                                              maxLines: 1,
                                                              overflow: TextOverflow.ellipsis,
                                                              style: TextStyle(
                                                                color: isCurrentSong ? Colors.blueAccent : Colors.white,
                                                                fontWeight: isCurrentSong ? FontWeight.bold : FontWeight.w600,
                                                                fontSize: 15,
                                                              ),
                                                            ),
                                                            const SizedBox(height: 3),
                                                            Text(
                                                              '${song.artist ?? "Artista desconocido"} • ${_formatDuration(song.duration)}',
                                                              maxLines: 1,
                                                              overflow: TextOverflow.ellipsis,
                                                              style: TextStyle(
                                                                color: isCurrentSong
                                                                    ? Colors.blueAccent.withValues(alpha: 0.8)
                                                                    : Colors.white54,
                                                                fontSize: 12.5,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),

                                                      // Estado de reproducción / Acción
                                                      Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          IconButton(
                                                            icon: const Icon(Icons.playlist_add_rounded, color: Colors.white54, size: 22),
                                                            onPressed: () => _showAddToPlaylistModal(context, song),
                                                            tooltip: 'Agregar a Lista',
                                                          ),
                                                          if (isCurrentSong)
                                                            Icon(
                                                              isPlaying ? Icons.volume_up_rounded : Icons.pause_circle_filled_rounded,
                                                              color: Colors.blueAccent,
                                                              size: 24,
                                                            )
                                                          else
                                                            const Icon(
                                                              Icons.play_arrow_rounded,
                                                              color: Colors.white38,
                                                              size: 22,
                                                            ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      );
                                    },
                                  ),

                            // Scroll Alfabético a la derecha (visible solo si no hay búsqueda)
                            if (_searchQuery.isEmpty && displaySongs.isNotEmpty)
                              Positioned(
                                right: 2,
                                top: 0,
                                bottom: 0,
                                width: 28,
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    return GestureDetector(
                                      onVerticalDragUpdate: (details) {
                                        _onAlphabetDrag(details.localPosition.dy, constraints.maxHeight);
                                      },
                                      onTapDown: (details) {
                                        _onAlphabetDrag(details.localPosition.dy, constraints.maxHeight);
                                      },
                                      child: Container(
                                        color: Colors.transparent,
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                          children: _alphabets.map((letter) {
                                            return Text(
                                              letter,
                                              style: TextStyle(
                                                color: _alphabetIndices.containsKey(letter)
                                                    ? Colors.blueAccent
                                                    : Colors.white24,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Buscador estilo Samsung One UI (Flotante Abajo)
                      Container(
                        margin: const EdgeInsets.fromLTRB(14, 6, 14, 8),
                        height: 52,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E1E2C),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.1),
                            width: 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: _searchController,
                          style: const TextStyle(color: Colors.white, fontSize: 14.5),
                          onChanged: (value) {
                            setState(() {
                              _searchQuery = value;
                            });
                          },
                          decoration: InputDecoration(
                            hintText: 'Buscar por título o artista...',
                            hintStyle: TextStyle(
                              color: Colors.white.withValues(alpha: 0.4),
                              fontSize: 14,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: Colors.blueAccent,
                              size: 22,
                            ),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.cancel_rounded,
                                      color: Colors.white54,
                                      size: 20,
                                    ),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {
                                        _searchQuery = '';
                                      });
                                    },
                                  )
                                : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),

                      // Espacio para la barra de navegación flotante y MiniPlayer
                      const SizedBox(height: 120),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
