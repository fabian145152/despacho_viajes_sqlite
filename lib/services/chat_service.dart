import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:audioplayers/audioplayers.dart';
import '../conexion.dart';

class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  WebSocketChannel? _channel;
  AudioPlayer? _audioPlayer;

  bool _isRunning = false;
  int _miId = 0;
  Timer? _pingTimer;

  bool _enPantallaDeChat = false;

  void iniciar(int miId) {
    if (_isRunning) return;
    _miId = miId;
    _isRunning = true;

    _audioPlayer = AudioPlayer();

    if (kDebugMode) print('🚀 ChatService iniciando para móvil: $_miId');
    _conectar();
  }

  void detener() {
    _isRunning = false;
    _pingTimer?.cancel();
    _channel?.sink.close();
    _channel = null;
    _audioPlayer?.dispose();
    _audioPlayer = null;
  }

  // 🔥 Métodos que usa el chat_screen.dart
  void entrarAlChat() => _enPantallaDeChat = true;
  void salirDelChat() => _enPantallaDeChat = false;

  void _conectar() {
    try {
      _channel = WebSocketChannel.connect(Uri.parse(Conexion.urlWebSocket));

      _channel!.sink
          .add(jsonEncode({"accion": "identificarse", "usuario_id": _miId}));
      if (kDebugMode)
        print('🟢 ChatService: Identificándose con el servidor...');

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (_channel != null) {
          _channel!.sink
              .add(jsonEncode({"accion": "ping", "usuario_id": _miId}));
        }
      });

      _channel!.stream.listen(
        (message) {
          final data = jsonDecode(message);
          if (data['tipo'] == 'nuevo_mensaje') {
            if (!_enPantallaDeChat) {
              if (kDebugMode)
                print('🔔 Mensaje en segundo plano: ${data['mensaje']}');
              _reproducirNotificacion();
            }
          }
        },
        onError: (error) {
          if (kDebugMode) print('❌ ChatService Error: $error');
          _reconectar();
        },
        onDone: () {
          if (kDebugMode) print('🔌 ChatService Desconectado');
          _reconectar();
        },
      );
    } catch (e) {
      if (kDebugMode) print('❌ Error conectando ChatService: $e');
      _reconectar();
    }
  }

  void _reconectar() {
    if (!_isRunning) return;
    Future.delayed(const Duration(seconds: 5), () {
      if (_isRunning) {
        if (kDebugMode) print('🔄 Intentando reconectar ChatService...');
        _conectar();
      }
    });
  }

  Future<void> _reproducirNotificacion() async {
    try {
      if (_audioPlayer == null) {
        _audioPlayer = AudioPlayer();
      }

      await _audioPlayer!.stop();
      _audioPlayer = AudioPlayer();
      await _audioPlayer!.play(AssetSource('sonido/notificacion.mp3'));

      if (kDebugMode) print('🔔 Notificación reproducida correctamente');
    } catch (e) {
      if (kDebugMode) print('❌ Error al reproducir audio: $e');
    }
  }
}
