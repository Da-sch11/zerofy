import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../services/audio_manager.dart';
import '../services/playlist_provider.dart';
import 'player_screen.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0A12),
        elevation: 0,
        title: const Text('Mis Favoritos ❤️', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          Consumer<PlaylistProvider>(
            builder: (context, provider, child) {
              final favoriteSongs = provider.favoriteSongs;
              if (favoriteSongs.isEmpty) return const SizedBox.shrink();
              return IconButton(
                icon: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFE91E63), size: 32),
                onPressed: () {
                  context.read<AudioManager>().loadPlaylist(favoriteSongs, 0);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen()));
                },
                tooltip: 'Reproducir Todo',
              );
            },
          ),
        ],
      ),
      body: Consumer<PlaylistProvider>(
        builder: (context, provider, child) {
          final favoriteSongs = provider.favoriteSongs;

          if (favoriteSongs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFE91E63).withValues(alpha: 0.15),
                        border: Border.all(color: const Color(0xFFE91E63).withValues(alpha: 0.4), width: 2),
                      ),
                      child: const Icon(Icons.favorite_rounded, size: 48, color: Color(0xFFE91E63)),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'No tienes favoritas aún',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Toca el icono del corazón en cualquier canción para guardarla en tus favoritos.',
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
            itemCount: favoriteSongs.length,
            itemBuilder: (context, index) {
              final song = favoriteSongs[index];

              return Consumer<AudioManager>(
                builder: (context, audioManager, child) {
                  final isCurrentSong = audioManager.currentSong?.id == song.id;
                  final isPlaying = isCurrentSong && audioManager.isPlaying;

                  return Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isCurrentSong ? Colors.blueAccent.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.04),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isCurrentSong ? Colors.blueAccent.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.06),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      leading: ClipRRect(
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
                              gradient: const LinearGradient(
                                colors: [Color(0xFFE91E63), Color(0xFF9C27B0)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(Icons.music_note_rounded, color: Colors.white, size: 24),
                          ),
                        ),
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isCurrentSong ? Colors.blueAccent : Colors.white,
                          fontWeight: isCurrentSong ? FontWeight.bold : FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        song.artist ?? 'Artista desconocido',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.favorite_rounded, color: Color(0xFFE91E63)),
                            onPressed: () {
                              provider.toggleFavorite(song);
                            },
                            tooltip: 'Quitar de Favoritos',
                          ),
                          Icon(
                            isPlaying ? Icons.volume_up_rounded : Icons.play_arrow_rounded,
                            color: isCurrentSong ? Colors.blueAccent : Colors.white38,
                          ),
                        ],
                      ),
                      onTap: () {
                        context.read<AudioManager>().loadPlaylist(favoriteSongs, index);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const PlayerScreen()));
                      },
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
