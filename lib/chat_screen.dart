import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:audioplayers/audioplayers.dart';
import 'conexion.dart';
import 'services/chat_service.dart';

class ChatScreen extends StatefulWidget {
  final int miId;
  final int otroId;
  final String nombreDestino;

  const ChatScreen({
    Key? key,
    this.miId = 1,
    this.otroId = 2,
    this.nombreDestino = 'Central de Despacho',
  }) : super(key: key);

  @override
  _ChatScreenState createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  List<Map<String, dynamic>> mensajes = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _conectado = false;
  String _errorConexion = "";
  bool _cargandoHistorial = true;
  Timer? _pollTimer;
  Set<int> _idsMostrados = {};

  @override
  void initState() {
    super.initState();
    ChatService().entrarAlChat();
    _iniciarChat();
  }

  @override
  void dispose() {
    ChatService().salirDelChat();
    _pollTimer?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _iniciarChat() async {
    await _cargarHistorial();
    _iniciarPolling();
  }

  Future<void> _cargarHistorial() async {
    try {
      final url = Uri.parse(
          '${Conexion.historialChat}?mi_id=${widget.miId}&otro_id=${widget.otroId}');
      final response = await http.get(url).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          mensajes = data.map((e) => Map<String, dynamic>.from(e)).toList();
          _idsMostrados = mensajes
              .map((m) => int.tryParse(m['id'].toString()) ?? 0)
              .where((id) => id > 0)
              .toSet();
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint("❌ Error cargando historial: $e");
      setState(() {
        _errorConexion = "No se pudo cargar el historial anterior.";
      });
    } finally {
      setState(() => _cargandoHistorial = false);
    }
  }

  void _iniciarPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _consultarNuevos();
    });
  }

  Future<void> _consultarNuevos() async {
    try {
      final url = Uri.parse(
          '${Conexion.obtenerMensajesNuevos}?mi_id=${widget.miId}&otro_id=${widget.otroId}&ultimo_id=0&marcar_leido=1');
      final resp = await http.get(url).timeout(const Duration(seconds: 5));

      if (resp.statusCode != 200) return;
      final data = jsonDecode(resp.body);
      if (data['ok'] != true) return;

      final lista = (data['mensajes'] ?? []) as List<dynamic>;
      bool hayNuevos = false;

      for (final m in lista) {
        final msg = Map<String, dynamic>.from(m);
        final id = int.tryParse(msg['id'].toString()) ?? 0;
        if (id > 0 && _idsMostrados.contains(id)) continue;

        if (id > 0) _idsMostrados.add(id);
        final emisor = int.tryParse(msg['emisor_id'].toString()) ?? 0;

        setState(() {
          mensajes.add(msg);
        });
        hayNuevos = true;

        if (emisor == widget.otroId) {
          _reproducirNotificacion();
        }
      }

      if (hayNuevos) {
        _scrollToBottom();
        setState(() {
          _conectado = true;
          _errorConexion = "";
        });
      } else {
        setState(() {
          _conectado = true;
          _errorConexion = "";
        });
      }
    } catch (e) {
      setState(() {
        _conectado = false;
        _errorConexion = "Error de conexión (polling)";
      });
    }
  }

  Future<void> _reproducirNotificacion() async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(AssetSource('sonido/notificacion.mp3'));
    } catch (e) {
      debugPrint('❌ Error al reproducir notificación: $e');
    }
  }

  Future<void> enviarMensaje() async {
    final texto = _controller.text.trim();
    if (texto.isEmpty) return;

    try {
      final url = Uri.parse(Conexion.enviarMensajeChat);
      final response = await http.post(url, body: {
        'emisor_id': widget.miId.toString(),
        'receptor_id': widget.otroId.toString(),
        'mensaje': texto,
      }).timeout(const Duration(seconds: 5));

      final data = jsonDecode(response.body);
      if (data['ok'] == true) {
        final idNuevo = int.tryParse(data['id_mensaje'].toString()) ?? 0;
        if (idNuevo > 0) _idsMostrados.add(idNuevo);

        setState(() {
          mensajes.add({
            'id': idNuevo,
            'emisor_id': widget.miId,
            'mensaje': texto,
            'leido': 0,
          });
        });
        _controller.clear();
        _scrollToBottom();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('Error al enviar: ${data['error'] ?? 'desconocido'}')),
        );
      }
    } catch (e) {
      debugPrint("❌ Error enviando mensaje: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo enviar el mensaje')),
      );
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.nombreDestino),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Icon(
              _conectado ? Icons.wifi : Icons.wifi_off,
              color: _conectado ? Colors.greenAccent : Colors.redAccent,
            ),
          )
        ],
      ),
      body: Column(
        children: [
          if (_errorConexion.isNotEmpty)
            Container(
              width: double.infinity,
              color: Colors.red[100],
              padding: const EdgeInsets.all(8),
              child: Text(_errorConexion,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                  textAlign: TextAlign.center),
            ),
          Expanded(
            child: _cargandoHistorial
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(8),
                    itemCount: mensajes.length,
                    itemBuilder: (context, index) {
                      final msg = mensajes[index];
                      final esMio =
                          msg['emisor_id'].toString() == widget.miId.toString();
                      final estaLeido = msg['leido'] != null &&
                          msg['leido'].toString() == '1';

                      return Align(
                        alignment: esMio
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: esMio ? Colors.blue[100] : Colors.grey[300],
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(12),
                              topRight: const Radius.circular(12),
                              bottomLeft: esMio
                                  ? const Radius.circular(12)
                                  : const Radius.circular(0),
                              bottomRight: esMio
                                  ? const Radius.circular(0)
                                  : const Radius.circular(12),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Flexible(
                                child: Text(msg['mensaje'],
                                    style: const TextStyle(fontSize: 16)),
                              ),
                              if (esMio) ...[
                                const SizedBox(width: 5),
                                Icon(
                                  Icons.done_all,
                                  size: 16,
                                  color: estaLeido ? Colors.blue : Colors.grey,
                                ),
                              ]
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: "Escribí un mensaje...",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey[200],
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 10),
                    ),
                    onSubmitted: (_) => enviarMensaje(),
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.white),
                    onPressed: enviarMensaje,
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}
