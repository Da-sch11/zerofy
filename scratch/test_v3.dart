import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import 'dart:io';

void main() async {
  print('Testing youtube_explode_dart 3.x - checking n parameter fix...');
  final yt = YoutubeExplode();
  try {
    final manifest = await yt.videos.streamsClient.getManifest('TIi69D8CpjU');
    final audio = manifest.audioOnly.sortByBitrate();
    if (audio.isNotEmpty) {
      final best = audio.first;
      final streamUrl = best.url.toString();
      print('Stream URL (first 200 chars): ${streamUrl.substring(0, 200)}');
      
      // Check if 'n' param is decoded - undecoded n param causes 403
      final uri = Uri.parse(streamUrl);
      print('n param: ${uri.queryParameters['n']}');
      print('ip param: ${uri.queryParameters['ip']}');
      
      // Test with proper headers mimicking Android
      final client = HttpClient();
      final req = await client.getUrl(best.url);
      req.headers.set('User-Agent', 'com.google.android.youtube/19.02.39 (Linux; U; Android 11) gzip');
      req.headers.set('Origin', 'https://www.youtube.com');
      req.headers.set('Referer', 'https://www.youtube.com');
      final res = await req.close();
      print('HTTP Status with Android UA: ${res.statusCode}');
      
      // Test with browser headers
      final req2 = await client.getUrl(best.url);
      req2.headers.set('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/121.0.0.0 Safari/537.36');
      final res2 = await req2.close();
      print('HTTP Status with Chrome UA: ${res2.statusCode}');
    }
  } catch (e) {
    print('Error: $e');
  } finally {
    yt.close();
  }
}
