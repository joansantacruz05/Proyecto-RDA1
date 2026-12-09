import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';
import '../config/api_config.dart';
import '../models/json_utils.dart';
import '../models/reserva_item.dart';
import '../models/servicio_item.dart';

class FieldValidationError {
  final String field;
  final String message;
  const FieldValidationError(this.field, this.message);
}

class ApiException implements Exception {
  final int status;
  final String code;
  final String title;
  final String detail;
  final String correlationId;
  final int? retryAfterSeconds;
  final List<FieldValidationError> fieldErrors;

  const ApiException({
    required this.status,
    required this.code,
    required this.title,
    required this.detail,
    required this.correlationId,
    this.retryAfterSeconds,
    this.fieldErrors = const [],
  });

  String get mensaje => detail;

  @override
  String toString() => detail;
}

class ApiService {
  static const _uuid = Uuid();
  static http.Client _client = http.Client();

  /// Permite inyectar un MockClient en pruebas unitarias (`flutter test`).
  static set httpClient(http.Client client) => _client = client;

  static Map<String, String> _headers({
    String? token,
    String? idempotencyKey,
    required String correlationId,
  }) =>
      {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'X-Correlation-ID': correlationId,
        if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        if (idempotencyKey != null && idempotencyKey.isNotEmpty)
          'Idempotency-Key': idempotencyKey,
      };

  static dynamic _decodificar(http.Response res, String sentCorrelationId) {
    final body = utf8.decode(res.bodyBytes);
    final corr = res.headers['x-correlation-id'] ??
        res.headers['X-Correlation-ID'] ??
        sentCorrelationId;

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return body.isEmpty ? null : jsonDecode(body);
    }

    String title = 'Error del servidor';
    String code = 'HTTP_${res.statusCode}';
    String detail = 'Error del servidor (HTTP ${res.statusCode}).';
    final fieldErrors = <FieldValidationError>[];

    try {
      final d = jsonDecode(body);
      if (d is Map) {
        title = (d['title'] ?? title).toString();
        code = (d['code'] ?? code).toString();
        detail = (d['detail'] ?? d['message'] ?? d['title'] ?? detail).toString();

        final rawErrors = d['errors'] ?? d['invalidParams'];
        if (rawErrors is List) {
          for (final item in rawErrors.whereType<Map>()) {
            final name = (item['field'] ?? item['name'] ?? '').toString().trim();
            final reason = (item['message'] ?? item['reason'] ?? '').toString().trim();
            if (name.isNotEmpty && reason.isNotEmpty) {
              fieldErrors.add(FieldValidationError(name, reason));
            }
          }
        }
      }
    } catch (_) {}

    final retryHeader = res.headers['retry-after'] ?? res.headers['Retry-After'];
    final retrySeconds = retryHeader != null ? int.tryParse(retryHeader) : null;

    if (res.statusCode >= 500) {
      detail = '$detail (Código de soporte: $corr)';
    }

    throw ApiException(
      status: res.statusCode,
      code: code,
      title: title,
      detail: detail,
      correlationId: corr,
      retryAfterSeconds: retrySeconds,
      fieldErrors: fieldErrors,
    );
  }

  /// 1. Listar catálogo: GET /alojamientos?page=1&limit=20
  static Future<List<ServicioItem>> getCatalogo({int page = 1, int limit = 20}) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/alojamientos?page=$page&limit=$limit');
    final res = await _client
        .get(uri, headers: _headers(correlationId: corr))
        .timeout(ApiConfig.timeoutLectura);

    final items = <ServicioItem>[];
    for (final json in extraerLista(_decodificar(res, corr))) {
      try {
        items.add(ServicioItem.fromJson(json));
      } catch (_) {}
    }
    return items;
  }

  /// 2. Detalle de alojamiento: GET /alojamientos/{id}
  static Future<ServicioItem> getDetalleAlojamiento(String id) async {
    final corr = _uuid.v4();
    final cleanId = Uri.encodeComponent(id);
    final uri = Uri.parse('${ApiConfig.baseUrl}/alojamientos/$cleanId');
    final res = await _client
        .get(uri, headers: _headers(correlationId: corr))
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    if (decoded is Map) {
      return ServicioItem.fromJson(Map<String, dynamic>.from(decoded));
    }
    throw ApiException(
      status: 404,
      code: 'NOT_FOUND',
      title: 'No encontrado',
      detail: 'Este alojamiento ya no está disponible',
      correlationId: corr,
    );
  }

  /// 3. Habitaciones de un alojamiento: GET /alojamientos/{id}/habitaciones
  static Future<List<RoomOptionItem>> getHabitaciones(String id) async {
    final corr = _uuid.v4();
    final cleanId = Uri.encodeComponent(id);
    final uri = Uri.parse('${ApiConfig.baseUrl}/alojamientos/$cleanId/habitaciones');
    final res = await _client
        .get(uri, headers: _headers(correlationId: corr))
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    final list = decoded is List ? decoded : extraerLista(decoded);
    return list
        .whereType<Map>()
        .map((m) => RoomOptionItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// 4. Disponibilidad por fechas: GET /alojamientos/{id}/availability?checkin&checkout&adults&rooms
  static Future<List<RoomOptionItem>> getDisponibilidadPorFechas({
    required String alojamientoId,
    required String checkin,
    required String checkout,
    required int adults,
    required int rooms,
  }) async {
    final corr = _uuid.v4();
    final cleanId = Uri.encodeComponent(alojamientoId);
    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/alojamientos/$cleanId/availability'
      '?checkin=$checkin&checkout=$checkout&adults=$adults&rooms=$rooms',
    );
    final res = await _client
        .get(uri, headers: _headers(correlationId: corr))
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    final rawOpts = extraerLista(decoded);
    return rawOpts.map(RoomOptionItem.fromJson).toList();
  }

  /// 5. Cotización con precio congelado: POST /alojamientos/availability
  static Future<QuoteBreakdown> cotizarEstancia({
    required String alojamientoId,
    required String tipoHabitacionCodigo,
    required String fechaInicio,
    required String fechaFin,
    required int cantidadHabitaciones,
    String planTarifaCodigo = 'FLEX_BB',
  }) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/alojamientos/availability');
    final res = await _client
        .post(
          uri,
          headers: _headers(correlationId: corr),
          body: jsonEncode({
            'alojamientoId': alojamientoId,
            'tipoHabitacionCodigo': tipoHabitacionCodigo,
            'fechaInicio': fechaInicio,
            'fechaFin': fechaFin,
            'cantidadHabitaciones': cantidadHabitaciones,
            'planTarifaCodigo': planTarifaCodigo,
          }),
        )
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    if (decoded is Map) {
      return QuoteBreakdown.fromJson(Map<String, dynamic>.from(decoded));
    }
    throw ApiException(
      status: 500,
      code: 'INVALID_QUOTE_RESPONSE',
      title: 'Error de cotización',
      detail: 'Respuesta de cotización inválida (Código de soporte: $corr)',
      correlationId: corr,
    );
  }

  /// 6. Crear reserva atómica: POST /alojamientos/orders/create (Timeout 45 s + Idempotency-Key)
  static Future<ReservaItem> crearReserva(
    Map<String, dynamic> payload, {
    required String idempotencyKey,
    required String token,
  }) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/alojamientos/orders/create');
    final res = await _client
        .post(
          uri,
          headers: _headers(
            token: token,
            idempotencyKey: idempotencyKey,
            correlationId: corr,
          ),
          body: jsonEncode(payload),
        )
        .timeout(ApiConfig.timeoutReserva);
    final decoded = _decodificar(res, corr);
    if (decoded is Map) {
      return ReservaItem.fromJson(Map<String, dynamic>.from(decoded));
    }
    throw ApiException(
      status: 500,
      code: 'INVALID_ORDER_RESPONSE',
      title: 'Error al procesar reserva',
      detail: 'Respuesta inesperada del servidor (Código de soporte: $corr)',
      correlationId: corr,
    );
  }

  /// 7. Mis reservas del cliente autenticado: GET /reservas/mias
  static Future<List<ReservaItem>> getMisReservas({required String token}) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/reservas/mias');
    final res = await _client
        .get(uri, headers: _headers(token: token, correlationId: corr))
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    final list = decoded is List ? decoded : extraerLista(decoded);
    return list
        .whereType<Map>()
        .map((m) => ReservaItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  /// 8. Cancelar reserva: POST /alojamientos/orders/{id}/cancel (Timeout 45 s + Idempotency-Key)
  static Future<Map<String, dynamic>> cancelarReserva(
    String reservaId, {
    required String motivo,
    required String idempotencyKey,
    required String token,
  }) async {
    final corr = _uuid.v4();
    final cleanId = Uri.encodeComponent(reservaId);
    final uri = Uri.parse('${ApiConfig.baseUrl}/alojamientos/orders/$cleanId/cancel');
    final res = await _client
        .post(
          uri,
          headers: _headers(
            token: token,
            idempotencyKey: idempotencyKey,
            correlationId: corr,
          ),
          body: jsonEncode({
            'motivo': motivo,
            'reason': motivo,
            'solicitadoPor': 'CLIENTE',
          }),
        )
        .timeout(ApiConfig.timeoutReserva);
    final decoded = _decodificar(res, corr);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
  }

  /// 9. Iniciar sesión: POST /auth/login
  static Future<Map<String, dynamic>> login({
    required String correo,
    required String contrasena,
  }) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/login');
    final res = await _client
        .post(
          uri,
          headers: _headers(correlationId: corr),
          body: jsonEncode({
            'correo': correo.trim().toLowerCase(),
            'contrasena': contrasena,
          }),
        )
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
  }

  /// 10. Registrarse: POST /auth/register
  static Future<Map<String, dynamic>> register({
    required String nombre,
    required String correo,
    required String contrasena,
    String? telefono,
  }) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/register');
    final res = await _client
        .post(
          uri,
          headers: _headers(correlationId: corr),
          body: jsonEncode({
            'nombre': nombre.trim(),
            'correo': correo.trim().toLowerCase(),
            'contrasena': contrasena,
            if (telefono != null && telefono.trim().isNotEmpty)
              'telefono': telefono.trim(),
          }),
        )
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
  }

  /// 11. Obtener perfil del usuario autenticado: GET /auth/me
  static Future<Map<String, dynamic>> getPerfil({required String token}) async {
    final corr = _uuid.v4();
    final uri = Uri.parse('${ApiConfig.baseUrl}/auth/me');
    final res = await _client
        .get(
          uri,
          headers: _headers(token: token, correlationId: corr),
        )
        .timeout(ApiConfig.timeoutLectura);
    final decoded = _decodificar(res, corr);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : <String, dynamic>{};
  }
}
