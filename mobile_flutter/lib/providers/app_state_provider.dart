import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/reserva_item.dart';
import '../models/servicio_item.dart';
import '../services/api_service.dart';

class AppStateProvider extends ChangeNotifier {
  static const _kTokenKey = 'luxestays_jwt_token';
  static const _kUserNameKey = 'luxestays_user_name';
  static const _kUserEmailKey = 'luxestays_user_email';
  static const _kUserPhoneKey = 'luxestays_user_phone';
  static const _kUserDocKey = 'luxestays_user_doc';
  static const _kUserDocTypeKey = 'luxestays_user_doc_type';

  String? _token;
  String? _usuarioNombre;
  String? _usuarioCorreo;
  String? _usuarioTelefono;
  String? _usuarioIdentificacion;
  String _usuarioTipoDocumento = 'CEDULA';

  List<ServicioItem> _catalogo = [];
  bool _cargandoCatalogo = false;
  String? _errorCatalogo;

  List<ReservaItem> _misReservas = [];
  bool _cargandoReservas = false;
  String? _errorReservas;
  int _epoch = 0; // Anti-stale counter (Sección 6.C de la guía)

  String? get token => _token;
  String? get usuarioNombre => _usuarioNombre;
  String? get usuarioCorreo => _usuarioCorreo;
  String? get usuarioTelefono => _usuarioTelefono;
  String? get usuarioIdentificacion => _usuarioIdentificacion;
  String get usuarioTipoDocumento => _usuarioTipoDocumento;

  List<ServicioItem> get catalogo => _catalogo;
  bool get cargandoCatalogo => _cargandoCatalogo;
  String? get errorCatalogo => _errorCatalogo;

  List<ReservaItem> get misReservas => _misReservas;
  bool get cargandoReservas => _cargandoReservas;
  String? get errorReservas => _errorReservas;
  int get epoch => _epoch;

  bool get tieneSesionValida {
    if (_token == null || _token!.isEmpty) return false;
    return !_esTokenExpirado(_token!);
  }

  Future<void> cargarSesionGuardada() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString(_kTokenKey);
    _usuarioTelefono = prefs.getString(_kUserPhoneKey);
    _usuarioIdentificacion = prefs.getString(_kUserDocKey);
    _usuarioTipoDocumento = prefs.getString(_kUserDocTypeKey) ?? 'CEDULA';

    if (savedToken != null && !_esTokenExpirado(savedToken)) {
      _token = savedToken;
      _usuarioNombre = prefs.getString(_kUserNameKey);
      _usuarioCorreo = prefs.getString(_kUserEmailKey);
      notifyListeners();
      await sincronizarPerfilCliente();
    } else if (savedToken != null) {
      await cerrarSesion();
    } else {
      notifyListeners();
    }
  }

  bool _esTokenExpirado(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return false;
      final normalized = base64Url.normalize(parts[1]);
      final payloadStr = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(payloadStr);
      if (payload is Map && payload['exp'] is num) {
        final expMillis = (payload['exp'] as num).toInt() * 1000;
        return DateTime.now().millisecondsSinceEpoch >= expMillis;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> guardarDatosCliente({
    String? nombre,
    String? correo,
    String? telefono,
    String? identificacion,
    String? tipoDocumento,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (nombre != null && nombre.trim().isNotEmpty) {
      _usuarioNombre = nombre.trim();
      await prefs.setString(_kUserNameKey, _usuarioNombre!);
    }
    if (correo != null && correo.trim().isNotEmpty) {
      _usuarioCorreo = correo.trim().toLowerCase();
      await prefs.setString(_kUserEmailKey, _usuarioCorreo!);
    }
    if (telefono != null && telefono.trim().isNotEmpty) {
      final cleanPhone = telefono.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.isNotEmpty) {
        _usuarioTelefono = cleanPhone;
        await prefs.setString(_kUserPhoneKey, _usuarioTelefono!);
      }
    }
    if (identificacion != null && identificacion.trim().isNotEmpty) {
      final cleanDoc = identificacion.trim();
      if (cleanDoc != '9999999999999') {
        _usuarioIdentificacion = cleanDoc;
        await prefs.setString(_kUserDocKey, _usuarioIdentificacion!);
      }
    }
    if (tipoDocumento != null && tipoDocumento.trim().isNotEmpty) {
      _usuarioTipoDocumento = tipoDocumento.trim();
      await prefs.setString(_kUserDocTypeKey, _usuarioTipoDocumento);
    }
    notifyListeners();
  }

  /// Sincroniza automáticamente nombre, correo, teléfono y cédula desde /auth/me y /reservas/mias.
  Future<void> sincronizarPerfilCliente() async {
    if (!tieneSesionValida) return;
    try {
      final perfil = await ApiService.getPerfil(token: _token!);
      await guardarDatosCliente(
        nombre: perfil['nombre']?.toString(),
        correo: perfil['correo']?.toString(),
        telefono: perfil['telefono']?.toString(),
        identificacion: perfil['identificacion']?.toString(),
      );
    } catch (_) {}

    if (_usuarioIdentificacion == null ||
        _usuarioIdentificacion!.isEmpty ||
        _usuarioTelefono == null ||
        _usuarioTelefono!.isEmpty) {
      try {
        final reservas = await ApiService.getMisReservas(token: _token!);
        for (final r in reservas) {
          if ((_usuarioIdentificacion == null || _usuarioIdentificacion!.isEmpty) &&
              r.titularIdentificacion != null &&
              r.titularIdentificacion!.isNotEmpty &&
              r.titularIdentificacion != '9999999999999') {
            await guardarDatosCliente(identificacion: r.titularIdentificacion);
          }
          if ((_usuarioTelefono == null || _usuarioTelefono!.isEmpty) &&
              r.titularTelefono != null &&
              r.titularTelefono!.isNotEmpty) {
            await guardarDatosCliente(telefono: r.titularTelefono);
          }
        }
      } catch (_) {}
    }
  }

  Future<void> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    final data = await ApiService.login(correo: correo, contrasena: contrasena);
    final accessToken = data['access_token']?.toString() ?? '';
    if (accessToken.isEmpty) {
      throw const ApiException(
        status: 401,
        code: 'UNAUTHORIZED',
        title: 'Acceso denegado',
        detail: 'No se recibió un token de sesión válido.',
        correlationId: 'LOGIN',
      );
    }
    final userMap = data['usuario'] is Map
        ? Map<String, dynamic>.from(data['usuario'] as Map)
        : const <String, dynamic>{};

    _token = accessToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTokenKey, _token!);

    await guardarDatosCliente(
      nombre: userMap['nombre']?.toString(),
      correo: userMap['correo']?.toString() ?? correo.trim().toLowerCase(),
      telefono: userMap['telefono']?.toString(),
      identificacion: userMap['identificacion']?.toString(),
    );
    await sincronizarPerfilCliente();
  }

  Future<void> registrarYEntrar({
    required String nombre,
    required String correo,
    required String contrasena,
    String? telefono,
    String? identificacion,
    String tipoDocumento = 'CEDULA',
  }) async {
    await ApiService.register(
      nombre: nombre,
      correo: correo,
      contrasena: contrasena,
      telefono: telefono,
    );
    await guardarDatosCliente(
      nombre: nombre,
      correo: correo,
      telefono: telefono,
      identificacion: identificacion,
      tipoDocumento: tipoDocumento,
    );
    await iniciarSesion(correo: correo, contrasena: contrasena);
  }

  Future<void> cerrarSesion() async {
    _token = null;
    _usuarioNombre = null;
    _usuarioCorreo = null;
    _misReservas = [];
    _epoch++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kTokenKey);
    await prefs.remove(_kUserNameKey);
    await prefs.remove(_kUserEmailKey);
    notifyListeners();
  }

  Future<void> cargarCatalogo({bool silencioso = false}) async {
    if (!silencioso) {
      _cargandoCatalogo = true;
      _errorCatalogo = null;
      notifyListeners();
    }
    try {
      final items = await ApiService.getCatalogo();
      _catalogo = items;
      _errorCatalogo = null;
    } catch (e) {
      if (!silencioso) {
        _errorCatalogo = e is ApiException
            ? e.detail
            : 'Sin conexión con el servidor. Verifica tu red e inténtalo de nuevo.';
      }
    } finally {
      if (!silencioso) {
        _cargandoCatalogo = false;
      }
      notifyListeners();
    }
  }

  /// Carga de Mis Reservas con control _epoch para descartar respuestas viejas de sondeo.
  Future<void> cargarMisReservas({bool silencioso = false}) async {
    if (!tieneSesionValida) {
      await cerrarSesion();
      throw const ApiException(
        status: 401,
        code: 'UNAUTHORIZED',
        title: 'Sesión expirada',
        detail: 'Inicia sesión para consultar tus reservas.',
        correlationId: 'LOCAL_AUTH',
      );
    }

    final myEpoch = ++_epoch;
    if (!silencioso) {
      _cargandoReservas = true;
      _errorReservas = null;
      notifyListeners();
    }

    try {
      final items = await ApiService.getMisReservas(token: _token!);
      if (myEpoch != _epoch) return;
      _misReservas = items;
      _errorReservas = null;
      for (final r in items) {
        if ((_usuarioIdentificacion == null || _usuarioIdentificacion!.isEmpty) &&
            r.titularIdentificacion != null &&
            r.titularIdentificacion!.isNotEmpty) {
          await guardarDatosCliente(identificacion: r.titularIdentificacion);
        }
        if ((_usuarioTelefono == null || _usuarioTelefono!.isEmpty) &&
            r.titularTelefono != null &&
            r.titularTelefono!.isNotEmpty) {
          await guardarDatosCliente(telefono: r.titularTelefono);
        }
      }
    } on ApiException catch (e) {
      if (myEpoch != _epoch) return;
      if (e.status == 401) {
        await cerrarSesion();
        rethrow;
      }
      if (!silencioso) _errorReservas = e.detail;
    } catch (_) {
      if (myEpoch != _epoch) return;
      if (!silencioso) {
        _errorReservas = 'No se pudieron cargar tus reservas. Reintenta.';
      }
    } finally {
      if (myEpoch == _epoch && !silencioso) {
        _cargandoReservas = false;
      }
      if (myEpoch == _epoch) notifyListeners();
    }
  }

  /// Cancela una reserva y actualiza inmediatamente el estado en memoria incrementando _epoch.
  Future<Map<String, dynamic>> cancelarReservaEnVivo({
    required ReservaItem reserva,
    required String motivo,
  }) async {
    if (!tieneSesionValida) {
      await cerrarSesion();
      throw const ApiException(
        status: 401,
        code: 'UNAUTHORIZED',
        title: 'Sesión expirada',
        detail: 'Inicia sesión para cancelar tu reserva.',
        correlationId: 'LOCAL_AUTH',
      );
    }

    final idempotencyKey = const Uuid().v4();
    final resp = await ApiService.cancelarReserva(
      reserva.orderId.isNotEmpty ? reserva.orderId : reserva.id,
      motivo: motivo,
      idempotencyKey: idempotencyKey,
      token: _token!,
    );

    _epoch++;
    _misReservas = _misReservas
        .map((r) => r.id == reserva.id ? r.copyWith(estado: 'CANCELLED') : r)
        .toList();
    notifyListeners();
    return resp;
  }
}
