import 'package:dio/dio.dart';

String safe(String s, int max) => s.length > max ? s.substring(0, max) : s;

void main() async {
  final dio = Dio();
  const videoId = 'TIi69D8CpjU';
  
  print('--- Test Piped API instances ---');
  
  // Official Piped instances with API
  final pipedInstances = [
    'https://pipedapi.kavin.rocks',
    'https://pipedapi.adminforge.de',
    'https://pipedapi.r4fournet.fr',
    'https://piped-api.privacy.com.de',
    'https://watchapi.whatever.social',
    'https://api.piped.yt',
    'https://piped-api.codespace.cz',
  ];
  
  for (final inst in pipedInstances) {
    try {
      final response = await dio.get(
        '$inst/streams/$videoId',
        options: Options(
          headers: {'User-Agent': 'SkyMusic/1.0 (Android)'},
          receiveTimeout: const Duration(seconds: 10),
          validateStatus: (_) => true,
        ),
      );
      print('\nPiped $inst: status=${response.statusCode}');
      if (response.statusCode == 200) {
        final audioStreams = (response.data?['audioStreams'] as List?) ?? [];
        print('  Audio streams: ${audioStreams.length}');
        if (audioStreams.isNotEmpty) {
          final url = audioStreams.first['url']?.toString() ?? '';
          print('  URL: ${safe(url, 80)}');
          // Test if URL works
          final headResp = await dio.head(url, options: Options(
            validateStatus: (_) => true,
            receiveTimeout: const Duration(seconds: 10),
          ));
          print('  HEAD status: ${headResp.statusCode} ${headResp.statusCode == 200 ? "✅ SUCCESS!" : "❌"}');
        }
      } else if (response.statusCode == 500) {
        print('  Error: ${safe(response.data?.toString() ?? '', 100)}');
      }
    } catch (e) {
      print('\nPiped $inst FAILED: ${safe(e.toString(), 80)}');
    }
  }
  
  print('\n--- Test Invidious with api=true filter ---');
  // Instances known to have api enabled
  final invInstances = [
    'https://inv.tux.pizza',
    'https://invidious.incogniweb.net',
    'https://invidious.lunar.icu',
    'https://vid.puffyan.us',
    'https://iv.nboeck.de',
    'https://invidious.flokinet.to',
    'https://yt.artemislena.eu',
    'https://invidious.io',
  ];
  
  for (final inst in invInstances) {
    try {
      final response = await dio.get(
        '$inst/api/v1/videos/$videoId',
        options: Options(
          headers: {'User-Agent': 'SkyMusic/1.0'},
          receiveTimeout: const Duration(seconds: 8),
          validateStatus: (_) => true,
        ),
      );
      print('\nInvidious $inst: status=${response.statusCode}');
      if (response.statusCode == 200) {
        final formats = (response.data?['adaptiveFormats'] as List?) ?? [];
        final audio = formats.where((f) => (f['type']?.toString() ?? '').startsWith('audio/')).toList();
        print('  Audio formats: ${audio.length} ✅');
        if (audio.isNotEmpty) {
          final url = audio.first['url']?.toString() ?? '';
          final headResp = await dio.head(url, options: Options(
            validateStatus: (_) => true,
            receiveTimeout: const Duration(seconds: 8),
          ));
          print('  Audio URL HEAD status: ${headResp.statusCode}');
        }
      }
    } catch (e) {
      print('\nInvidious $inst FAILED: ${safe(e.toString(), 60)}');
    }
  }
}
