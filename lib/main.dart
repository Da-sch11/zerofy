import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'core/theme.dart';
import 'screens/splash_screen.dart';
import 'services/audio_manager.dart';
import 'services/download_provider.dart';
import 'services/playlist_provider.dart';
import 'services/stream_proxy_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AudioManager()),
        ChangeNotifierProvider(create: (_) => DownloadProvider()),
        ChangeNotifierProvider(create: (_) => PlaylistProvider()),
      ],
      child: const MainApp(),
    ),
  );

  _initializeServices();
}

Future<void> _initializeServices() async {
  try {
    await StreamProxyService.init();

    await JustAudioBackground.init(
      androidNotificationChannelId:
          'com.ryanheise.bg_demo.channel.audio',
      androidNotificationChannelName: 'Audio playback',
      androidNotificationOngoing: true,
      androidNotificationIcon: 'mipmap/launcher_icon',
    );
  } catch (e) {
    debugPrint('Error inicializando servicios: $e');
  }
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zerofy',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const SplashScreen(),
    );
  }
}