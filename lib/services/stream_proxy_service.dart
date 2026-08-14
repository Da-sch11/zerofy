import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Proxy HTTP local en 127.0.0.1 para reproducir streams de YouTube.
///
/// Resuelve 3 problemas críticos:
/// 1. Auto-coincidencia de User-Agent con el cliente de YouTube (iOS vs Android vs Web)
///    para evitar errores 403 Forbidden de googlevideo.com.
/// 2. Inicialización asíncrona segura con Completer (garantiza que el servidor está listo antes de generar la URL).
/// 3. Reenvío transparente de solicitudes Range (necesario para seek y buffering en ExoPlayer).
class StreamProxyService {
  static HttpServer? _server;
  static int _port = 0;
  static Completer<void>? _initCompleter;

  static final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..autoUncompress = true;

  /// Inicializa el servidor proxy local de forma segura y libre de race-conditions.
  static Future<void> init() async {
    if (_server != null) return;
    if (_initCompleter != null) return _initCompleter!.future;

    _initCompleter = Completer<void>();
    try {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _port = _server!.port;
      debugPrint('🚀 [PROXY] Servidor proxy activo en http://127.0.0.1:$_port');

      _server!.listen(_handleRequest, onError: (e) {
        debugPrint('❌ [PROXY ERROR] Error en listener del servidor: $e');
      });

      _initCompleter!.complete();
    } catch (e) {
      debugPrint('❌ [PROXY INIT ERROR] No se pudo iniciar el servidor proxy: $e');
      _initCompleter!.completeError(e);
      _initCompleter = null;
    }
  }

  /// Retorna la URL proxiada en 127.0.0.1 asegurando que el servidor esté activo.
  static Future<String> getProxyUrl(String targetUrl) async {
    if (targetUrl.startsWith('http://127.0.0.1')) return targetUrl;

    await init();

    if (_server == null || _port == 0) {
      debugPrint('⚠️ [PROXY] Servidor proxy no disponible, usando URL directa');
      return targetUrl;
    }

    final encoded = Uri.encodeComponent(targetUrl);
    return 'http://127.0.0.1:$_port/play?url=$encoded';
  }

  /// Selecciona el User-Agent exacto según el tipo de cliente de YouTube en la URL.
  static String _selectUserAgent(String url) {
    if (url.contains('c=IOS')) {
      return 'com.google.ios.youtube/19.29.1 (iPhone14,3; U; CPU iOS 16_4 like Mac OS X)';
    } else if (url.contains('c=ANDROID_MUSIC') || url.contains('c=ANDROID')) {
      return 'com.google.android.youtube/19.29.37 (Linux; U; Android 11) gzip';
    } else if (url.contains('c=TV') || url.contains('c=TV_EMBEDDED')) {
      return 'Mozilla/5.0 (SMART-TV; LINUX; Tizen 6.0) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/88.0.4324.182 TV Safari/537.36';
    }
    return 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
  }

  static Future<void> _handleRequest(HttpRequest request) async {
    final targetUrlParam = request.uri.queryParameters['url'];
    if (targetUrlParam == null || targetUrlParam.isEmpty) {
      request.response.statusCode = HttpStatus.badRequest;
      await request.response.close();
      return;
    }

    // Solicitudes HEAD: Responder 200 OK inmediatamente (usado por ExoPlayer para verificar disponibilidad)
    if (request.method == 'HEAD') {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.set('Accept-Ranges', 'bytes');
      request.response.headers.set('Content-Type', 'audio/mp4');
      request.response.headers.set('Connection', 'keep-alive');
      await request.response.close();
      return;
    }

    try {
      final targetUri = Uri.parse(targetUrlParam);
      final clientReq = await _client.getUrl(targetUri);

      // Usar el User-Agent correspondiente al cliente que generó el manifest de la URL
      final userAgent = _selectUserAgent(targetUrlParam);
      clientReq.headers.set('User-Agent', userAgent);
      clientReq.headers.set('Accept', '*/*');
      clientReq.headers.set('Accept-Language', 'en-US,en;q=0.9');
      clientReq.headers.set('Connection', 'keep-alive');

      if (targetUrlParam.contains('googlevideo.com')) {
        clientReq.headers.set('Origin', 'https://www.youtube.com');
        clientReq.headers.set('Referer', 'https://www.youtube.com/');
      }

      // Reenviar header Range si ExoPlayer lo solicitó (para buffering y seek)
      final rangeHeader = request.headers.value('range');
      if (rangeHeader != null) {
        clientReq.headers.set('Range', rangeHeader);
      }

      final clientRes = await clientReq.close();

      request.response.statusCode = clientRes.statusCode;

      // Reenviar encabezados relevantes desde el CDN de YouTube hacia ExoPlayer
      clientRes.headers.forEach((name, values) {
        final lower = name.toLowerCase();
        if (lower != 'transfer-encoding' &&
            lower != 'content-encoding' &&
            lower != 'connection') {
          for (final value in values) {
            try {
              request.response.headers.add(name, value);
            } catch (_) {}
          }
        }
      });

      await clientRes.pipe(request.response);
    } catch (e) {
      debugPrint('❌ [PROXY FORWARD ERROR] Error reenviando stream: $e');
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }
}
