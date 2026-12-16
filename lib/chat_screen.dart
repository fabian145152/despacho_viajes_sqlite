import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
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
  // ignore: library_private_types_in_public_api
  _ChatScreenState createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late WebSocketChannel channel;
  List<dynamic> mensajes = [];
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AudioPlayer _audioPlayer = AudioPlayer();

  bool _conectado = false;
  String _errorConexion = "";
  bool _cargandoHistorial = true;

  @override
  void initState() {
    super.initState();
    ChatService().entrarAlChat();
    _iniciarChat();
  }

  @override
  void dispose() {
    ChatService().salirDelChat();

    channel.sink.close();
    _controller.dispose();
    _scrollController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _iniciarChat() async {
    await _cargarHistorial();
    _conectarWebSocket();
  }

  Future<void> _reproducirNotificacion() async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.play(AssetSource('sonido/notificacion.mp3'));
    } catch (e) {
      debugPrint('❌ Error al reproducir notificación: $e');
    }
  }

  Future<void> _cargarHistorial() async {
    try {
      final url = Uri.parse(
          '${Conexion.historialChat}?mi_id=${widget.miId}&otro_id=${widget.otroId}');
      final response = await http.get(url).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        setState(() {
          mensajes = data;
        });
        _scrollToBottom();

        // 🔥 Apenas carga el historial, avisamos que leímos los mensajes pendientes
        _marcarComoLeido();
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

  void _conectarWebSocket() {
    try {
      channel = WebSocketChannel.connect(Uri.parse(Conexion.urlWebSocket));

      channel.sink.add(
          jsonEncode({"accion": "identificarse", "usuario_id": widget.miId}));

      setState(() {
        _conectado = true;
        _errorConexion = "";
      });

      // 🔥 NUEVO: Apenas conecta el WebSocket, avisamos que leímos el historial
      Future.delayed(const Duration(milliseconds: 500), () {
        _marcarComoLeido();
      });

      channel.stream.listen(
        (message) {
          final data = jsonDecode(message);

          if (data['tipo'] == 'nuevo_mensaje') {
            setState(() {
              mensajes.add({
                'emisor_id': data['emisor_id'],
                'mensaje': data['mensaje'],
                'leido': 0 // 🔥 Entra como no leído
              });
            });

            _reproducirNotificacion();
            _scrollToBottom();
            _marcarComoLeido(); // 🔥 Avisamos al servidor que lo leímos
          }

          // 🔥 Si el otro leyó mis mensajes, actualizo los tildes a azul
          if (data['tipo'] == 'mensaje_leido') {
            if (data['receptor_id'].toString() == widget.otroId.toString()) {
              setState(() {
                for (var m in mensajes) {
                  if (m['emisor_id'].toString() == widget.miId.toString()) {
                    m['leido'] = 1; // Marco todos los míos como leídos
                  }
                }
              });
            }
          }
        },
        onError: (error) {
          setState(() {
            _conectado = false;
            _errorConexion = "Error de conexión en tiempo real";
          });
        },
        onDone: () {
          setState(() {
            _conectado = false;
            _errorConexion = "Desconectado del servidor";
          });
        },
      );
    } catch (e) {
      setState(() {
        _conectado = false;
        _errorConexion = "No se pudo conectar al servidor WebSocket";
      });
    }
  }

  // 🔥 Función para enviar el aviso de "leído" al servidor
  void _marcarComoLeido() {
    if (_conectado && channel != null) {
      channel.sink.add(jsonEncode({
        "accion": "marcar_leido",
        "emisor_id": widget.otroId, // El que envió (el operador)
        "receptor_id": widget.miId // El que lee (yo)
      }));
    }
  }

  void enviarMensaje() {
    if (_controller.text.trim().isEmpty) return;
    if (!_conectado) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay conexión con el servidor')),
      );
      return;
    }

    final texto = _controller.text.trim();

    channel.sink.add(jsonEncode({
      "accion": "enviar_mensaje",
      "emisor_id": widget.miId,
      "receptor_id": widget.otroId,
      "mensaje": texto
    }));

    setState(() {
      mensajes.add({
        'emisor_id': widget.miId,
        'mensaje': texto,
        'leido': 0 // 🔥 Lo agrego como no leído (tilde gris)
      });
    });

    _controller.clear();
    _scrollToBottom();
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
                              // 🔥 Si el mensaje es mío, dibujo el doble tilde
                              if (esMio) ...[
                                const SizedBox(width: 5),
                                Icon(
                                  Icons.done_all, // Doble tilde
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
