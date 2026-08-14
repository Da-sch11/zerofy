import 'package:flutter/material.dart';
import 'package:on_audio_query/on_audio_query.dart';

class CustomPlaylist {
  final String id;
  String name;
  final DateTime createdAt;
  final List<SongModel> songs;

  CustomPlaylist({
    required this.id,
    required this.name,
    required this.createdAt,
    List<SongModel>? songs,
  }) : songs = songs ?? [];
}

class PlaylistProvider extends ChangeNotifier {
  final List<CustomPlaylist> _playlists = [
    CustomPlaylist(
      id: 'fav_default',
      name: 'Mis Favoritas ❤️',
      createdAt: DateTime.now(),
    ),
    CustomPlaylist(
      id: 'gym_default',
      name: 'Entrenamiento ⚡',
      createdAt: DateTime.now(),
    ),
  ];

  List<CustomPlaylist> get playlists => _playlists;

  CustomPlaylist get favoritesPlaylist => _playlists.firstWhere(
        (p) => p.id == 'fav_default',
        orElse: () => CustomPlaylist(id: 'fav_default', name: 'Mis Favoritas ❤️', createdAt: DateTime.now()),
      );

  List<SongModel> get favoriteSongs => favoritesPlaylist.songs;

  bool isFavorite(int songId) {
    return favoritesPlaylist.songs.any((s) => s.id == songId);
  }

  void toggleFavorite(SongModel song) {
    if (isFavorite(song.id)) {
      removeSongFromPlaylist('fav_default', song.id);
    } else {
      addSongToPlaylist('fav_default', song);
    }
    notifyListeners();
  }

  void createPlaylist(String name) {
    if (name.trim().isEmpty) return;
    final newPlaylist = CustomPlaylist(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name.trim(),
      createdAt: DateTime.now(),
    );
    _playlists.add(newPlaylist);
    notifyListeners();
  }

  void deletePlaylist(String id) {
    _playlists.removeWhere((p) => p.id == id);
    notifyListeners();
  }

  void renamePlaylist(String id, String newName) {
    if (newName.trim().isEmpty) return;
    final index = _playlists.indexWhere((p) => p.id == id);
    if (index != -1) {
      _playlists[index].name = newName.trim();
      notifyListeners();
    }
  }

  void addSongToPlaylist(String playlistId, SongModel song) {
    final playlist = _playlists.firstWhere((p) => p.id == playlistId, orElse: () => CustomPlaylist(id: '', name: '', createdAt: DateTime.now()));
    if (playlist.id.isNotEmpty) {
      if (!playlist.songs.any((s) => s.id == song.id)) {
        playlist.songs.add(song);
        notifyListeners();
      }
    }
  }

  void removeSongFromPlaylist(String playlistId, int songId) {
    final playlist = _playlists.firstWhere((p) => p.id == playlistId, orElse: () => CustomPlaylist(id: '', name: '', createdAt: DateTime.now()));
    if (playlist.id.isNotEmpty) {
      playlist.songs.removeWhere((s) => s.id == songId);
      notifyListeners();
    }
  }

  bool isSongInPlaylist(String playlistId, int songId) {
    final playlist = _playlists.firstWhere((p) => p.id == playlistId, orElse: () => CustomPlaylist(id: '', name: '', createdAt: DateTime.now()));
    return playlist.songs.any((s) => s.id == songId);
  }
}
