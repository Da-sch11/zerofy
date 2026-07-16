import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../services/audio_manager.dart';
import '../widgets/mini_player.dart';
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
  List<SongModel> _songs = [];
  final Map<String, int> _alphabetIndices = {};
  
  final List<String> _alphabets = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("");

  @override
  void initState() {
    super.initState();
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    // Solicitar permisos de audio/almacenamiento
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
    if (_songs.length == songs.length) return; // Ya calculado
    _songs = songs;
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
      // ListTile height es aproximadamente 72.0
      _scrollController.animateTo(
        index * 72.0,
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

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Canciones'),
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
                    child: Text('No se encontraron canciones', style: TextStyle(color: Colors.white70)),
                  );
                }

                // Asegurar que estén en orden alfabético
                List<SongModel> songs = item.data!;
                songs.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
                _calculateAlphabetIndices(songs);

                return SafeArea(
                  child: Column(
                    children: [
                    Expanded(
                      child: Stack(
                        children: [
                          ListView.builder(
                            controller: _scrollController,
                            itemCount: songs.length,
                            itemExtent: 72.0, // Altura fija para scroll preciso
                            itemBuilder: (context, index) {
                              return ListTile(
                                leading: QueryArtworkWidget(
                                  id: songs[index].id,
                                  type: ArtworkType.AUDIO,
                                  nullArtworkWidget: const CircleAvatar(
                                    backgroundColor: Color(0xFF111111),
                                    child: Icon(Icons.music_note, color: Colors.blueAccent),
                                  ),
                                ),
                                title: Text(
                                  songs[index].title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: Text(
                                  songs[index].artist ?? 'Artista desconocido',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white54),
                                ),
                                onTap: () {
                                  // Iniciar reproduccion global
                                  context.read<AudioManager>().loadPlaylist(songs, index);
                                  
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const PlayerScreen(),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                          // Scroll Alfabético a la derecha
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: 30,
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
                                          style: const TextStyle(
                                            color: Colors.blueAccent,
                                            fontSize: 12,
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
                    const MiniPlayer(), // Mini player persistente abajo
                  ],
                ));
              },
            ),
    );
  }
}
