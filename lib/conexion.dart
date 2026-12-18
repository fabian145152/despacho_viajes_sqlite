class Conexion {
  // ⚙️ CONFIGURACIÓN ACTUAL (API HTTP)
  static String ip = "181.47.100.96";
  static String puerto = "8081";

  // 🌐 GENERADOR DE URL BASE (HTTP)
  static String get baseUrl {
    if (puerto.isEmpty) {
      return "http://$ip/despacho_server/php/01_mapeo";
    } else {
      return "http://$ip:$puerto/despacho_server/php/01_mapeo";
    }
  }

  // 🔗 RUTAS ESPECÍFICAS (HTTP - Viajes / Login)
  static String get login => "$baseUrl/login.php";
  static String get actualizarLogin => "$baseUrl/actualizar_login.php";
  static String get actualizarActivo => "$baseUrl/actualizar_activo.php";
  static String get obtenerViajesPendientes =>
      "$baseUrl/obtener_viajes_pendientes.php";
  static String get asignarViaje => "$baseUrl/asignar_viaje.php";
  static String get recibirUbicacion => "$baseUrl/recibir.php";
  static String get obtenerViajeEstado => "$baseUrl/obtener_viaje_estado.php";
  static String get cambiarAEnCurso => "$baseUrl/cambiar_a_en_curso.php";
  static String get finalizarViaje => "$baseUrl/finalizar_viaje.php";

  // ==========================================
  // 💬 RUTAS PARA EL CHAT (POLLING HTTP)
  // ==========================================
  static String get chatBaseUrl =>
      "http://$ip:$puerto/despacho_server/php/00_administracion/chat";

  static String get historialChat => "$chatBaseUrl/historial.php";
  static String get enviarMensajeChat => "$chatBaseUrl/enviar_mensaje.php";
  static String get obtenerMensajesNuevos =>
      "$chatBaseUrl/obtener_mensajes_nuevos.php";
}
