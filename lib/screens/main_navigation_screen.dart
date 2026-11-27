import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'playlists_screen.dart';
import 'songs_screen.dart';
import 'download_screen.dart';
import 'favorites_screen.dart';
import '../widgets/mini_player.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  // 5 Pantallas según el orden especificado por el usuario
  final List<Widget> _screens = const [
    HomeScreen(),         // 1. Home / Inicio
    PlaylistsScreen(),    // 2. Listas de reproducción (crear, editar, eliminar)
    SongsScreen(),        // 3. Canciones descargadas / en el teléfono
    DownloadScreen(),     // 4. Descargar música / Buscador YouTube
    FavoritesScreen(),    // 5. Mis Canciones Favoritas
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A12),
      body: Stack(
        children: [
          // Pantalla actual mantenida en estado con IndexedStack
          IndexedStack(
            index: _currentIndex,
            children: _screens,
          ),

          // Capa flotante inferior: MiniPlayer + Barra de Navegación Estilo Flotante de 5 Íconos
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Reproductor flotante MiniPlayer
                  const MiniPlayer(),

                  const SizedBox(height: 4),

                  // Barra de Navegación Flotante Estilo Píldora de 5 Íconos
                  _buildFloatingPillNavigationBar(),

                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// BARRA DE NAVEGACIÓN FLOTANTE DE 5 ÍCONOS CON GLASSMORPHISM Y BOTÓN ROSA BRILLANTE
  Widget _buildFloatingPillNavigationBar() {
    return Container(
      width: 340,
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0xEE1E1E2C),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 20,
            spreadRadius: 2,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _buildNavItem(index: 0, icon: Icons.home_rounded, label: 'Inicio'),
          _buildNavItem(index: 1, icon: Icons.tune_rounded, label: 'Listas'),
          _buildNavItem(index: 2, icon: Icons.queue_music_rounded, label: 'Teléfono'),
          _buildNavItem(index: 3, icon: Icons.cloud_download_rounded, label: 'Descargar'),
          _buildNavItem(index: 4, icon: Icons.favorite_rounded, label: 'Favoritos'),
        ],
      ),
    );
  }

  Widget _buildNavItem({required int index, required IconData icon, required String label}) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        width: 44,
        height: 44,
        decoration: isSelected
            ? BoxDecoration(
                color: const Color(0xFFE91E63), // Color rosa/magenta brillante idéntico a la maqueta
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE91E63).withValues(alpha: 0.5),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ],
              )
            : const BoxDecoration(
                color: Colors.transparent,
                shape: BoxShape.circle,
              ),
        child: Icon(
          icon,
          color: isSelected ? Colors.white : Colors.white60,
          size: 22,
        ),
      ),
    );
  }
}
