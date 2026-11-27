import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:provider/provider.dart';

import '../screens/player_screen.dart';
import '../services/audio_manager.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioManager>(
      builder: (context, audioManager, child) {
        final song = audioManager.currentSong;
        final title = audioManager.displayTitle;
        final artist = audioManager.displayArtist;
        final thumbnail = audioManager.displayThumbnail;

        if (song == null && title == 'Sin reproducción') return const SizedBox.shrink();

        Widget artworkWidget;
        if (song != null) {
          artworkWidget = QueryArtworkWidget(
            id: song.id,
            type: ArtworkType.AUDIO,
            artworkWidth: 45,
            artworkHeight: 45,
            nullArtworkWidget: Container(
              width: 45,
              height: 45,
              color: const Color(0xFF111130),
              child: const Icon(Icons.music_note, color: Colors.blueAccent),
            ),
          );
        } else if (thumbnail != null && thumbnail.isNotEmpty) {
          artworkWidget = Image.network(
            thumbnail,
            width: 45,
            height: 45,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 45,
              height: 45,
              color: const Color(0xFF111130),
              child: const Icon(Icons.music_note, color: Colors.blueAccent),
            ),
          );
        } else {
          artworkWidget = Container(
            width: 45,
            height: 45,
            color: const Color(0xFF111130),
            child: const Icon(Icons.music_note, color: Colors.blueAccent),
          );
        }

        return GestureDetector(
          onTap: () {
            if (title != 'Sin reproducción') {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const PlayerScreen(),
                ),
              );
            }
          },
          child: Container(
            height: 65,
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A3A),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.5),
                  blurRadius: 10,
                  offset: const Offset(0, 5),
                ),
              ],
              border: Border.all(color: Colors.blueAccent.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const SizedBox(width: 10),
                // Portada
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: artworkWidget,
                ),
                const SizedBox(width: 12),
                // Info
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                // Controles
                IconButton(
                  icon: Icon(
                    audioManager.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                  onPressed: () {
                    if (audioManager.isPlaying) {
                      audioManager.audioPlayer.pause();
                    } else {
                      audioManager.audioPlayer.play();
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.skip_next_rounded, color: Colors.white, size: 30),
                  onPressed: () => audioManager.playNext(),
                ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        );
      },
    );
  }
}
