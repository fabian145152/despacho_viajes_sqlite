class Conexion {
  // ⚙️ CONFIGURACIÓN ACTUAL
  static String ip = "181.47.100.96";
  static String puerto = "8081";

  // 🌐 GENERADOR DE URL BASE
  static String get baseUrl {
    if (puerto.isEmpty) {
      return "http://$ip/app_despacho/viajes_server/php/01_mapeo";
    } else {
      return "http://$ip:$puerto/app_despacho/viajes_server/php/01_mapeo";
    }
  }

  // 🔗 RUTAS ESPECÍFICAS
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
  // 🔌 CONFIGURACIÓN WEBSOCKET (CHAT)
  // ==========================================
  static const String puertoWs = "8080";
  static String get urlWebSocket => "ws://$ip:$puertoWs";

  // ==========================================
  // 🔥 RUTA PARA EL HISTORIAL DEL CHAT
  // ==========================================
  // Apunta a la carpeta real donde guardaste historial.php
  static String get historialChat =>
      "http://$ip/app_despacho/viajes_server/php/00_administracion/chat/historial.php";
}
