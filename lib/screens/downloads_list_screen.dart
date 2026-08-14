import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_manager.dart';
import '../services/download_provider.dart';
import '../services/download_service.dart';
import 'player_screen.dart';

class DownloadsListScreen extends StatelessWidget {
  const DownloadsListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Mis Descargas', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Consumer<DownloadProvider>(
        builder: (context, provider, child) {
          final activeIds = provider.activeDownloads.keys.toList();
          final downloadedFiles = provider.downloadedFileNames.toList();

          if (activeIds.isEmpty && downloadedFiles.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.download_done, size: 80, color: Colors.white24),
                  SizedBox(height: 16),
                  Text('Aún no tienes descargas', style: TextStyle(color: Colors.white54, fontSize: 16)),
                ],
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              if (activeIds.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text('Descargando...', style: TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final videoId = activeIds[index];
                      final progress = provider.activeDownloads[videoId] ?? 0.0;
                      return ListTile(
                        leading: const CircularProgressIndicator(color: Colors.blueAccent),
                        title: const Text('Descargando canción...', style: TextStyle(color: Colors.white)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: progress,
                              backgroundColor: Colors.white12,
                              color: Colors.blueAccent,
                            ),
                            const SizedBox(height: 4),
                            Text('${(progress * 100).toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                      );
                    },
                    childCount: activeIds.length,
                  ),
                ),
              ],

              if (downloadedFiles.isNotEmpty) ...[
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text('Completadas', style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final fileName = downloadedFiles[index];
                      // fileName format is "Title - Artist.mp3" or .m4a or .webm
                      final cleanName = fileName
                          .replaceAll('.mp3', '')
                          .replaceAll('.m4a', '')
                          .replaceAll('.webm', '');
                      final parts = cleanName.split(' - ');
                      final title = parts.isNotEmpty ? parts[0] : cleanName;
                      final artist = parts.length > 1 ? parts.sublist(1).join(' - ') : 'Desconocido';

                      return ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xFF1A1A3A),
                          child: Icon(Icons.music_note, color: Colors.greenAccent),
                        ),
                        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(artist, style: const TextStyle(color: Colors.white54), maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing: const Icon(Icons.play_circle_fill, color: Colors.greenAccent, size: 28),
                        onTap: () async {
                          final skyMusicDir = await DownloadService.getStorageDirectory();
                          final filePath = '${skyMusicDir.path}/$fileName';
                          if (context.mounted) {
                            context.read<AudioManager>().playLocalFile(
                              filePath: filePath,
                              title: title,
                              artist: artist,
                            );
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PlayerScreen(),
                              ),
                            );
                          }
                        },
                      );
                    },
                    childCount: downloadedFiles.length,
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          );
        },
      ),
    );
  }
}
