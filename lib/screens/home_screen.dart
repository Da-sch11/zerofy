import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

import '../services/audio_manager.dart';
import '../services/download_provider.dart';
import '../services/download_service.dart';
import 'download_screen.dart';
import 'downloads_list_screen.dart';
import 'favorites_screen.dart';
import 'playlists_screen.dart';
import 'player_screen.dart';
import 'songs_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final OnAudioQuery _audioQuery = OnAudioQuery();

  List<SongModel> _allLocalSongs = [];
  List<SongModel> _localSearchResults = [];
  List<dynamic> _youtubeSearchResults = [];

  List<dynamic> _topGlobalHits = [];
  bool _isLoadingTopHits = true;
  bool _isSearching = false;
  bool _isYoutubeSearching = false;

  @override
  void initState() {
    super.initState();
    _loadLocalSongs();
    _fetchTopHits();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLocalSongs() async {
    final status = await Permission.audio.status;
    if (status.isGranted) {
      final songs = await _audioQuery.querySongs(
        sortType: null,
        orderType: OrderType.ASC_OR_SMALLER,
        uriType: UriType.EXTERNAL,
        ignoreCase: true,
      );
      if (mounted) {
        setState(() {
          _allLocalSongs = songs;
        });
      }
    }
  }

  Future<void> _fetchTopHits() async {
    setState(() {
      _isLoadingTopHits = true;
    });
    try {
      final hits = await DownloadService.getTopGlobalHits();
      if (mounted) {
        setState(() {
          _topGlobalHits = hits;
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingTopHits = false;
        });
      }
    }
  }

  void _onSearchChanged(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() {
        _isSearching = false;
        _localSearchResults = [];
        _youtubeSearchResults = [];
      });
      return;
    }

    final localMatches = _allLocalSongs.where((song) {
      final title = song.title.toLowerCase();
      final artist = (song.artist ?? '').toLowerCase();
      return title.contains(q) || artist.contains(q);
    }).toList();

    setState(() {
      _isSearching = true;
      _localSearchResults = localMatches;
    });
  }

  Future<void> _performYoutubeSearch([String? customQuery]) async {
    final query = customQuery ?? _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isSearching = true;
      _isYoutubeSearching = true;
    });

    try {
      final results = await DownloadService.searchSongs(query);
      if (mounted) {
        setState(() {
          _youtubeSearchResults = results;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error en búsqueda de YouTube: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isYoutubeSearching = false;
        });
      }
    }
  }

  void _showDownloadOptionsModal(Map<String, dynamic> song) {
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
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A12),
      body: SafeArea(
        child: Column(
          children: [
            // Cabecera Principal (Now Playing / Last Played + Notification Bell)
            _buildHeader(context),

            const SizedBox(height: 16),

            // Buscador Híbrido Estilo Pill (Dispositivo + YouTube)
            _buildSearchBar(),

            const SizedBox(height: 14),

            // Contenido Principal Scrollable
            Expanded(
              child: _isSearching ? _buildSearchResultsView() : _buildMainHomeContent(),
            ),
          ],
        ),
      ),
    );
  }

  /// CABECERA PRINCIPAL REVOLUCIONADA
  /// Muestra la canción sonando o la última reproduciéndose a la izquierda y la campanita con notificaciones a la derecha
  Widget _buildHeader(BuildContext context) {
    return Consumer2<AudioManager, DownloadProvider>(
      builder: (context, audioManager, downloadProvider, child) {
        final title = audioManager.displayTitle;
        final artist = audioManager.displayArtist;
        final thumbnail = audioManager.displayThumbnail;
        final currentSong = audioManager.currentSong;
        final isPlaying = audioManager.isPlaying;
        final isLastPlayed = audioManager.isLastPlayedState;
        final hasNotifications = downloadProvider.hasNewCompletedDownload;
        final unreadCount = downloadProvider.unreadDownloadsCount;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
          child: Row(
            children: [
              // Sección izquierda: Tarjeta Canción Reproduciendo / Última Reproducida
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (currentSong != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const PlayerScreen()),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141426),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isPlaying ? Colors.blueAccent.withValues(alpha: 0.6) : Colors.white.withValues(alpha: 0.08),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isPlaying ? Colors.blueAccent.withValues(alpha: 0.25) : Colors.black.withValues(alpha: 0.4),
                          blurRadius: 12,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        // Portada / Avatar de la canción
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: currentSong != null
                                  ? QueryArtworkWidget(
                                      id: currentSong.id,
                                      type: ArtworkType.AUDIO,
                                      artworkWidth: 44,
                                      artworkHeight: 44,
                                      nullArtworkWidget: _buildDefaultArtCover(),
                                    )
                                  : (thumbnail != null && thumbnail.isNotEmpty
                                      ? Image.network(
                                          thumbnail,
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => _buildDefaultArtCover(),
                                        )
                                      : _buildDefaultArtCover()),
                            ),
                            if (isPlaying)
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.blueAccent, width: 2),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(width: 12),

                        // Info de canción
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isPlaying ? Colors.greenAccent : (isLastPlayed ? Colors.orangeAccent : Colors.blueAccent),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    isPlaying ? 'REPRODUCIENDO' : (isLastPlayed ? 'ÚLTIMA REPRODUCIDA' : 'MI MÚSICA'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: isPlaying ? Colors.greenAccent : Colors.white54,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.white54,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Botón Reproducir / Pausa Rápido
                        IconButton(
                          icon: Icon(
                            isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                            color: Colors.blueAccent,
                            size: 32,
                          ),
                          onPressed: () {
                            if (isPlaying) {
                              audioManager.audioPlayer.pause();
                            } else {
                              audioManager.audioPlayer.play();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Botón Campanita con Notificación de Descarga
              GestureDetector(
                onTap: () {
                  downloadProvider.clearNotifications();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const DownloadsListScreen()),
                  );
                },
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFF141426),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: hasNotifications ? Colors.redAccent.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.1),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: hasNotifications ? Colors.redAccent.withValues(alpha: 0.3) : Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        hasNotifications ? Icons.notifications_active : Icons.notifications_none_rounded,
                        color: hasNotifications ? Colors.redAccent : Colors.white70,
                        size: 24,
                      ),
                      if (hasNotifications)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.redAccent,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              unreadCount > 0 ? '$unreadCount' : '',
                              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDefaultArtCover() {
    return Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2B2D42), Color(0xFF1A1B28)],
        ),
      ),
      child: const Icon(Icons.music_note_rounded, color: Colors.blueAccent, size: 22),
    );
  }

  /// BUSCADOR HÍBRIDO (Búsqueda en dispositivo local y YouTube)
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: const Color(0xFF161626),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: TextField(
          controller: _searchController,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          onChanged: _onSearchChanged,
          onSubmitted: (query) => _performYoutubeSearch(query),
          decoration: InputDecoration(
            hintText: 'Buscar canción en el teléfono o YouTube...',
            hintStyle: const TextStyle(color: Colors.white38, fontSize: 13.5),
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.blueAccent, size: 22),
            suffixIcon: _searchController.text.isNotEmpty
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.clear_rounded, color: Colors.white54, size: 20),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.travel_explore_rounded, color: Colors.blueAccent, size: 22),
                        onPressed: () => _performYoutubeSearch(),
                        tooltip: 'Buscar en YouTube',
                      ),
                    ],
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ),
    );
  }

  /// VISTA DE RESULTADOS DE BÚSQUEDA HÍBRIDA
  Widget _buildSearchResultsView() {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      children: [
        // Botón de forzar búsqueda en YouTube
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF1E1E38),
            foregroundColor: Colors.blueAccent,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
          onPressed: () => _performYoutubeSearch(),
          icon: _isYoutubeSearching
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blueAccent))
              : const Icon(Icons.youtube_searched_for_rounded),
          label: Text(
            _isYoutubeSearching ? 'Buscando en YouTube...' : 'Buscar "${_searchController.text}" en YouTube (Donwloader-yt)',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),

        const SizedBox(height: 16),

        // Sección 1: Resultados Locales
        Row(
          children: [
            const Icon(Icons.phone_android_rounded, color: Colors.blueAccent, size: 18),
            const SizedBox(width: 8),
            Text(
              'EN TU DISPOSITIVO (${_localSearchResults.length})',
              style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_localSearchResults.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12.0),
            child: Text('No hay coincidencias locales', style: TextStyle(color: Colors.white38, fontSize: 13)),
          )
        else
          ..._localSearchResults.map((song) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: QueryArtworkWidget(
                    id: song.id,
                    type: ArtworkType.AUDIO,
                    artworkWidth: 44,
                    artworkHeight: 44,
                    nullArtworkWidget: _buildDefaultArtCover(),
                  ),
                ),
                title: Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: Text(song.artist ?? 'Artista desconocido', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                trailing: const Icon(Icons.play_arrow_rounded, color: Colors.blueAccent),
                onTap: () {
                  context.read<AudioManager>().loadPlaylist([song], 0);
                },
             )),

        const SizedBox(height: 20),

        // Sección 2: Resultados de YouTube
        Row(
          children: [
            const Icon(Icons.cloud_download_rounded, color: Colors.redAccent, size: 18),
            const SizedBox(width: 8),
            Text(
              'EN YOUTUBE / DONWLOADER-YT (${_youtubeSearchResults.length})',
              style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_youtubeSearchResults.isEmpty && !_isYoutubeSearching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12.0),
            child: Text('Presiona el botón de búsqueda arriba para obtener opciones de YouTube', style: TextStyle(color: Colors.white38, fontSize: 13)),
          )
        else
          ..._youtubeSearchResults.map((song) {
            final videoId = song['id'];
            final title = song['title'];
            final artist = song['artist'] ?? 'Desconocido';
            final thumbnail = song['thumbnail'] ?? '';

            Future<Null> playSongAndOpenPlayer() async {
              final audioManager = context.read<AudioManager>();

              if (audioManager.currentStreamSong?['id'] == videoId) {
                if (audioManager.isPlaying) {
                  await audioManager.audioPlayer.pause();
                } else {
                  await audioManager.audioPlayer.play();
                }
                return;
              }

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Cargando "$title"...'),
                  duration: const Duration(seconds: 2),
                  backgroundColor: Colors.blueAccent,
                ),
              );

              try {
                final streamUrl = await DownloadService.getStreamUrl(
                  videoId,
                  title: title,
                  artist: artist,
                );
                if (mounted) {
                  await audioManager.playStreamUrl(
                    videoId: videoId,
                    streamUrl: streamUrl,
                    title: title,
                    artist: artist,
                    thumbnail: thumbnail,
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
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                }
              }
            }

            return ListTile(
              contentPadding: EdgeInsets.zero,
              onTap: playSongAndOpenPlayer,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  thumbnail,
                  width: 50,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildDefaultArtCover(),
                ),
              ),
              title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.play_arrow_rounded, color: Colors.blueAccent),
                    onPressed: playSongAndOpenPlayer,
                  ),
                  IconButton(
                    icon: const Icon(Icons.download_rounded, color: Colors.greenAccent),
                    onPressed: () => _showDownloadOptionsModal(song),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  /// CONTENIDO PRINCIPAL DE HOME (Fiel al diseño proporcionado por el usuario)
  Widget _buildMainHomeContent() {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 10),
      children: [
        // 1. Sección "Tus Listas" (Carrusel Horizontal)
        _buildSectionHeader('Tus Accesos Directos', () {}),
        const SizedBox(height: 12),
        SizedBox(
          height: 110,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              _buildCategoryCard(
                title: 'Canciones Locales',
                icon: Icons.queue_music,
                colors: [const Color(0xFF6A11CB), const Color(0xFF2575FC)],
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SongsScreen())),
              ),
              _buildCategoryCard(
                title: 'Descargar Música',
                icon: Icons.cloud_download_rounded,
                colors: [const Color(0xFFFF416C), const Color(0xFFFF4B2B)],
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadScreen())),
              ),
              _buildCategoryCard(
                title: 'Mis Favoritos',
                icon: Icons.favorite_rounded,
                colors: [const Color(0xFFE91E63), const Color(0xFF9C27B0)],
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FavoritesScreen())),
              ),
              _buildCategoryCard(
                title: 'Listas de Música',
                icon: Icons.tune_rounded,
                colors: [const Color(0xFF00BCD4), const Color(0xFF3F51B5)],
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PlaylistsScreen())),
              ),
              _buildCategoryCard(
                title: 'Mis Descargas',
                icon: Icons.download_done_rounded,
                colors: [const Color(0xFF11998E), const Color(0xFF38EF7D)],
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsListScreen())),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // 2. Sección "Canciones Descargadas" (En lugar de Top Artistas como pidió el usuario)
        _buildSectionHeader('Canciones Descargadas', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadsListScreen()));
        }),
        const SizedBox(height: 12),
        _buildDownloadedSongsSection(),

        const SizedBox(height: 24),

        // 3. Sección "Top Mundial & Lanzamientos" (Consulta de YouTube)
        _buildSectionHeader('Top Mundial & Lanzamientos', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const DownloadScreen()));
        }),
        const SizedBox(height: 12),
        _buildTopGlobalHitsSection(),
        const SizedBox(height: 120),
      ],
    );
  }

  Widget _buildSectionHeader(String title, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              letterSpacing: 0.5,
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70),
            onPressed: onTap,
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryCard({
    required String title,
    required IconData icon,
    required List<Color> colors,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: colors.first.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: Colors.white, size: 28),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// CANCIONES DESCARGADAS (SECCIÓN SOLICITADA EN REEMPLAZO DE TOP ARTISTAS)
  Widget _buildDownloadedSongsSection() {
    return Consumer<DownloadProvider>(
      builder: (context, downloadProvider, child) {
        final downloadedFiles = downloadProvider.downloadedFileNames.toList();

        if (downloadedFiles.isEmpty) {
          return Container(
            height: 100,
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF141426),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_download_rounded, color: Colors.blueAccent, size: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text('No hay descargas aún', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      SizedBox(height: 4),
                      Text('Busca y descarga canciones desde el buscador', style: TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        return SizedBox(
          height: 130,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: downloadedFiles.length,
            itemBuilder: (context, index) {
              final fileName = downloadedFiles[index];
              final cleanName = fileName.replaceAll('.mp3', '').replaceAll('.m4a', '').replaceAll('.webm', '');
              final parts = cleanName.split(' - ');
              final title = parts.isNotEmpty ? parts[0] : cleanName;
              final artist = parts.length > 1 ? parts.sublist(1).join(' - ') : 'Desconocido';
              final filePath = '/storage/emulated/0/Music/Zerofy/$fileName';

              return GestureDetector(
                onTap: () {
                  context.read<AudioManager>().playLocalFile(
                        filePath: filePath,
                        title: title,
                        artist: artist,
                      );
                },
                child: Container(
                  width: 110,
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF161628),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Colors.greenAccent, Colors.teal],
                          ),
                        ),
                        child: const Icon(Icons.music_note_rounded, color: Colors.black, size: 26),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white54, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  /// TOP MUNDIAL Y TENDENCIAS (DE YOUTUBE VÍA DONWLOADER-YT)
  Widget _buildTopGlobalHitsSection() {
    if (_isLoadingTopHits) {
      return const SizedBox(
        height: 180,
        child: Center(
          child: CircularProgressIndicator(color: Colors.blueAccent),
        ),
      );
    }

    if (_topGlobalHits.isEmpty) {
      return Container(
        height: 130,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF141426),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'No se pudo obtener tendencias musicales',
              style: TextStyle(color: Colors.white70, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blueAccent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _fetchTopHits,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Reintentar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 200,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _topGlobalHits.length,
        itemBuilder: (context, index) {
          final song = _topGlobalHits[index];
          final videoId = song['id'];
          final title = song['title'];
          final artist = song['artist'] ?? 'Desconocido';
          final thumbnail = song['thumbnail'] ?? '';
          Future<Null> playSongAndOpenPlayer() async {
            final audioManager = context.read<AudioManager>();

            if (audioManager.currentStreamSong?['id'] == videoId) {
              if (audioManager.isPlaying) {
                await audioManager.audioPlayer.pause();
              } else {
                await audioManager.audioPlayer.play();
              }
              return;
            }

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Cargando "$title"...'),
                duration: const Duration(seconds: 2),
                backgroundColor: Colors.blueAccent,
              ),
            );

            try {
              final streamUrl = await DownloadService.getStreamUrl(
                videoId,
                title: title,
                artist: artist,
              );
              if (mounted) {
                await audioManager.playStreamUrl(
                  videoId: videoId,
                  streamUrl: streamUrl,
                  title: title,
                  artist: artist,
                  thumbnail: thumbnail,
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
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            }
          }

          return GestureDetector(
            onTap: playSongAndOpenPlayer,
            child: Container(
              width: 150,
              margin: const EdgeInsets.only(right: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF161628),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                        child: Image.network(
                          thumbnail,
                          width: 150,
                          height: 100,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(height: 100, color: const Color(0xFF202035)),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.blueAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.all(10.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                        const SizedBox(height: 6),
                        GestureDetector(
                          onTap: () => _showDownloadOptionsModal(song),
                          child: Row(
                            children: const [
                              Icon(Icons.download_rounded, color: Colors.greenAccent, size: 14),
                              SizedBox(width: 4),
                              Text('Descargar', style: TextStyle(color: Colors.greenAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
