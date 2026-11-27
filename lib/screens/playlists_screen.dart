import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../services/audio_manager.dart';
import '../services/playlist_provider.dart';
import 'player_screen.dart';

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  void _showCreatePlaylistDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF161628),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Nueva Lista de Reproducción', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            autofocus: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Nombre de la lista (ej. Favoritas, Gym...)',
              hintStyle: const TextStyle(color: Colors.white38),
              filled: true,
              fillColor: const Color(0xFF0F0F1A),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE91E63),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  context.read<PlaylistProvider>().createPlaylist(controller.text.trim());
                  Navigator.pop(context);
                }
              },
              child: const Text('Crear', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _showOptionsModal(BuildContext context, CustomPlaylist playlist) {
    final renameController = TextEditingController(text: playlist.name);

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141426),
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
                Text('Opciones de "${playlist.name}"', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(Icons.edit_rounded, color: Colors.blueAccent),
                  title: const Text('Renombrar lista', style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(context);
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: const Color(0xFF161628),
                        title: const Text('Renombrar Lista', style: TextStyle(color: Colors.white)),
                        content: TextField(
                          controller: renameController,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(filled: true, fillColor: Color(0xFF0F0F1A)),
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
                            onPressed: () {
                              context.read<PlaylistProvider>().renamePlaylist(playlist.id, renameController.text);
                              Navigator.pop(context);
                            },
                            child: const Text('Guardar'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.delete_forever_rounded, color: Colors.redAccent),
                  title: const Text('Eliminar lista', style: TextStyle(color: Colors.redAccent)),
                  onTap: () {
                    context.read<PlaylistProvider>().deletePlaylist(playlist.id);
                    Navigator.pop(context);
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
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A12),
        elevation: 0,
        title: const Text('Mis Listas de Reproducción', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.playlist_add_rounded, color: Color(0xFFE91E63), size: 28),
            onPressed: () => _showCreatePlaylistDialog(context),
            tooltip: 'Crear Lista',
          ),
        ],
      ),
      body: Consumer<PlaylistProvider>(
        builder: (context, provider, child) {
          final playlists = provider.playlists;

          if (playlists.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.queue_music_rounded, size: 70, color: Colors.white24),
                  const SizedBox(height: 16),
                  const Text('No tienes listas de reproducción', style: TextStyle(color: Colors.white54, fontSize: 16)),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE91E63),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: () => _showCreatePlaylistDialog(context),
                    icon: const Icon(Icons.add_rounded, color: Colors.white),
                    label: const Text('Crear Primera Lista', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: 0.9,
            ),
            itemCount: playlists.length,
            itemBuilder: (context, index) {
              final playlist = playlists[index];
              final songCount = playlist.songs.length;

              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PlaylistDetailScreen(playlist: playlist),
                    ),
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF161628),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.4),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Carátula con Gradiente Neón
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                            gradient: LinearGradient(
                              colors: index % 2 == 0
                                  ? [const Color(0xFFE91E63), const Color(0xFF9C27B0)]
                                  : [const Color(0xFF00BCD4), const Color(0xFF3F51B5)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              const Icon(Icons.music_note_rounded, size: 50, color: Colors.white70),
                              Positioned(
                                top: 6,
                                right: 6,
                                child: IconButton(
                                  icon: const Icon(Icons.more_vert_rounded, color: Colors.white70),
                                  onPressed: () => _showOptionsModal(context, playlist),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Info de la lista
                      Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              playlist.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$songCount ${songCount == 1 ? 'canción' : 'canciones'}',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

/// DETALLE DE LA LISTA DE REPRODUCCIÓN (Lista de canciones guardadas)
class PlaylistDetailScreen extends StatelessWidget {
  final CustomPlaylist playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A12),
        title: Text(playlist.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          if (playlist.songs.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFE91E63), size: 32),
              onPressed: () {
                context.read<AudioManager>().loadPlaylist(playlist.songs, 0);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen()));
              },
              tooltip: 'Reproducir Todo',
            ),
        ],
      ),
      body: Consumer<PlaylistProvider>(
        builder: (context, provider, child) {
          final currentPlaylist = provider.playlists.firstWhere(
            (p) => p.id == playlist.id,
            orElse: () => playlist,
          );

          if (currentPlaylist.songs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.queue_music_rounded, size: 60, color: Colors.white24),
                    SizedBox(height: 16),
                    Text('Esta lista está vacía', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(
                      'Puedes agregar canciones a esta lista seleccionándolas desde la pantalla de Canciones.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 120),
            itemCount: currentPlaylist.songs.length,
            itemBuilder: (context, index) {
              final song = currentPlaylist.songs[index];

              return ListTile(
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: QueryArtworkWidget(
                    id: song.id,
                    type: ArtworkType.AUDIO,
                    artworkWidth: 46,
                    artworkHeight: 46,
                    nullArtworkWidget: Container(
                      width: 46,
                      height: 46,
                      color: const Color(0xFF1A1A2E),
                      child: const Icon(Icons.music_note_rounded, color: Color(0xFFE91E63)),
                    ),
                  ),
                ),
                title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(song.artist ?? 'Artista desconocido', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                trailing: IconButton(
                  icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.redAccent),
                  onPressed: () {
                    context.read<PlaylistProvider>().removeSongFromPlaylist(playlist.id, song.id);
                  },
                  tooltip: 'Quitar de la lista',
                ),
                onTap: () {
                  context.read<AudioManager>().loadPlaylist(currentPlaylist.songs, index);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen()));
                },
              );
            },
          );
        },
      ),
    );
  }
}
