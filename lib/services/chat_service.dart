import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import '../conexion.dart';

class ChatService {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;
  ChatService._internal();

  Timer? _pollTimer;
  AudioPlayer? _audioPlayer;

  bool _isRunning = false;
  int _miId = 0;
  int _otroId = 0;
  bool _enPantallaDeChat = false;

  int _ultimoId = 0;
  final Set<int> _idsNotificados = {};

  void Function(Map<String, dynamic>)? onMensajeNuevo;

  void iniciar(int miId, int otroId) {
    if (_isRunning) return;
    _miId = miId;
    _otroId = otroId;
    _isRunning = true;

    _audioPlayer ??= AudioPlayer();

    if (kDebugMode) print('🚀 ChatService iniciado (polling): $miId -> $otroId');

    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _consultarMensajesNuevos();
    });
  }

  void detener() {
    _isRunning = false;
    _pollTimer?.cancel();
    _pollTimer = null;
    _audioPlayer?.dispose();
    _audioPlayer = null;
    _idsNotificados.clear();
    _ultimoId = 0;
  }

  void entrarAlChat() => _enPantallaDeChat = true;
  void salirDelChat() => _enPantallaDeChat = false;

  Future<void> _consultarMensajesNuevos() async {
    if (!_isRunning) return;
    try {
      final url = Uri.parse(
          '${Conexion.obtenerMensajesNuevos}?mi_id=$_miId&otro_id=$_otroId&ultimo_id=$_ultimoId&marcar_leido=1');
      final resp = await http.get(url).timeout(const Duration(seconds: 5));

      if (resp.statusCode != 200) return;
      final data = jsonDecode(resp.body);
      if (data['ok'] != true) return;

      final lista = (data['mensajes'] ?? []) as List<dynamic>;
      for (final m in lista) {
        final msg = Map<String, dynamic>.from(m);
        final id = int.tryParse(msg['id'].toString()) ?? 0;
        final emisor = int.tryParse(msg['emisor_id'].toString()) ?? 0;

        if (id > _ultimoId) _ultimoId = id;

        if (id > 0 && _idsNotificados.contains(id)) {
          continue;
        }
        if (id > 0) _idsNotificados.add(id);

        if (emisor == _otroId && !_enPantallaDeChat) {
          await _reproducirNotificacion();
        }
        onMensajeNuevo?.call(msg);
      }
    } catch (e) {
      if (kDebugMode) print('❌ ChatService polling error: $e');
    }
  }

  Future<void> _reproducirNotificacion() async {
    try {
      _audioPlayer ??= AudioPlayer();
      await _audioPlayer!.stop();
      await _audioPlayer!.play(AssetSource('sonido/notificacion.mp3'));
    } catch (e) {
      if (kDebugMode) print('❌ Error audio: $e');
    }
  }
}