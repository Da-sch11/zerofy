import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';
import '../services/audio_manager.dart';
import '../services/download_service.dart';
import '../services/download_provider.dart';
import 'downloads_list_screen.dart';
import 'player_screen.dart';

class DownloadScreen extends StatefulWidget {
  const DownloadScreen({super.key});

  @override
  State<DownloadScreen> createState() => _DownloadScreenState();
}

class _DownloadScreenState extends State<DownloadScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _searchResults = [];
  bool _isLoading = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch() async {
    if (_searchController.text.trim().isEmpty) return;
    
    setState(() {
      _isLoading = true;
      _searchResults = [];
    });

    try {
      final results = await DownloadService.searchSongs(_searchController.text);
      setState(() {
        _searchResults = results;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error en la búsqueda: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _togglePlayPause(Map<String, dynamic> song) async {
    final videoId = song['id'];
    final audioManager = context.read<AudioManager>();

    // Si ya es la canción que se está reproduciendo actualmente
    if (audioManager.currentStreamSong?['id'] == videoId) {
      if (audioManager.isPlaying) {
        await audioManager.audioPlayer.pause();
      } else {
        await audioManager.audioPlayer.play();
      }
      return;
    }

    // Mostrar feedback de carga
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cargando "${song['title']}"...'),
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.blueAccent,
      ),
    );

    try {
      final streamUrl = await DownloadService.getStreamUrl(
        videoId,
        title: song['title'],
        artist: song['artist'],
      );
      if (mounted) {
        await audioManager.playStreamUrl(
          videoId: videoId,
          streamUrl: streamUrl,
          title: song['title'],
          artist: song['artist'] ?? 'Desconocido',
          thumbnail: song['thumbnail'],
        );
        if (context.mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PlayerScreen()),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        _showErrorDialog('Error al reproducir', e);
      }
    }
  }

  void _showErrorDialog(String title, dynamic error) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E38),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.bug_report, color: Colors.redAccent),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: SelectableText(
            error.toString(),
            style: const TextStyle(color: Colors.white70, fontSize: 12, fontFamily: 'monospace'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar', style: TextStyle(color: Colors.blueAccent)),
          ),
        ],
      ),
    );
  }

  void _showDownloadOptions(Map<String, dynamic> song) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111111),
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
                  style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                ListTile(
                  leading: const Icon(Icons.high_quality, color: Colors.blueAccent),
                  title: const Text('Alta Calidad (320 kbps)', style: TextStyle(color: Colors.white)),
                  subtitle: const Text('Mejor sonido, mayor tamaño', style: TextStyle(color: Colors.white54)),
                  onTap: () {
                    Navigator.pop(context);
                    _startDownload(song, 'high');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.audiotrack, color: Colors.white70),
                  title: const Text('Calidad Media (128 kbps)', style: TextStyle(color: Colors.white)),
                  subtitle: const Text('Ahorro de espacio', style: TextStyle(color: Colors.white54)),
                  onTap: () {
                    Navigator.pop(context);
                    _startDownload(song, 'medium');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _startDownload(Map<String, dynamic> song, String quality) async {
    // Mostrar un SnackBar de inicio
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Iniciando descarga de ${song['title']}...'),
        backgroundColor: Colors.blueAccent,
        duration: const Duration(seconds: 2),
      ),
    );

    try {
      if (mounted) {
        Navigator.pop(context); // Cerrar el modal de opciones
      }
      
      await context.read<DownloadProvider>().startDownload(song, quality);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('¡Descarga completada!\nGuardado en Sky Music'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        _showErrorDialog('Error al descargar', e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: const Text('Buscar Canciones', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_done_rounded, color: Colors.blueAccent),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const DownloadsListScreen()),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Nombre de la canción o artista...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: const Color(0xFF1A1A3A),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: const Icon(Icons.search, color: Colors.blueAccent),
                    ),
                    onSubmitted: (_) => _performSearch(),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.blueAccent,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_forward, color: Colors.white),
                    onPressed: _performSearch,
                  ),
                ),
              ],
            ),
          ),
          if (_isLoading)
            const Expanded(child: Center(child: CircularProgressIndicator(color: Colors.blueAccent))),
          if (!_isLoading && _searchResults.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const _EmptySearchAnimation(),
                    const SizedBox(height: 30),
                    const Text('Busca tu música favorita para descargar', style: TextStyle(color: Colors.white54, fontSize: 16)),
                  ],
                ),
              ),
            ),
          if (!_isLoading && _searchResults.isNotEmpty)
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 120),
                itemCount: _searchResults.length,
                itemBuilder: (context, index) {
                  final song = _searchResults[index];
                  
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        song['thumbnail'] ?? '',
                        width: 55,
                        height: 55,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 55,
                          height: 55,
                          color: const Color(0xFF111130),
                          child: const Icon(Icons.music_note, color: Colors.blueAccent),
                        ),
                      ),
                    ),
                    title: Text(
                      song['title'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      song['artist'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white54),
                    ),
                    trailing: Consumer2<DownloadProvider, AudioManager>(
                      builder: (context, provider, audioManager, child) {
                        final videoId = song['id'];
                        final title = song['title'];
                        final artist = song['artist'] ?? 'Desconocido';
                        
                        final isDownloaded = provider.isDownloaded(title, artist);
                        final downloadProgress = provider.getDownloadProgress(videoId);
                        final isCurrentlyPlaying = audioManager.currentStreamSong?['id'] == videoId;
                        final isPlaying = isCurrentlyPlaying && audioManager.isPlaying;
                        
                        Widget downloadWidget;
                        if (isDownloaded) {
                          downloadWidget = const Icon(Icons.check_circle, color: Colors.greenAccent, size: 28);
                        } else if (downloadProgress != null) {
                          downloadWidget = SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              value: downloadProgress > 0 ? downloadProgress : null,
                              color: Colors.blueAccent,
                              strokeWidth: 3,
                            ),
                          );
                        } else {
                          downloadWidget = IconButton(
                            icon: const Icon(Icons.download_rounded, color: Colors.white),
                            onPressed: () => _showDownloadOptions(song),
                          );
                        }

                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                                color: Colors.blueAccent,
                                size: 35,
                              ),
                              onPressed: () => _togglePlayPause(song),
                            ),
                            const SizedBox(width: 8),
                            downloadWidget,
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
        ],
      )),
    );
  }
}

class _EmptySearchAnimation extends StatefulWidget {
  const _EmptySearchAnimation();

  @override
  State<_EmptySearchAnimation> createState() => _EmptySearchAnimationState();
}

class _EmptySearchAnimationState extends State<_EmptySearchAnimation> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 100 + (_controller.value * 80),
              height: 100 + (_controller.value * 80),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.blueAccent.withOpacity((1.0 - _controller.value) * 0.3),
              ),
            ),
            Container(
              width: 80 + (_controller.value * 40),
              height: 80 + (_controller.value * 40),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.cyanAccent.withOpacity((1.0 - _controller.value) * 0.5),
              ),
            ),
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black,
                boxShadow: [
                  BoxShadow(
                    color: Colors.blueAccent.withOpacity(0.5),
                    blurRadius: 20,
                    spreadRadius: 2,
                  ),
                ],
                border: Border.all(color: Colors.blueAccent, width: 2),
              ),
              child: const Icon(Icons.search_rounded, size: 40, color: Colors.white),
            ),
          ],
        );
      },
    );
  }
}
