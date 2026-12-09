import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../models/servicio_item.dart';
import '../providers/app_state_provider.dart';
import '../services/api_service.dart';
import '../utils/luxe_ui.dart';
import '../utils/validators.dart';
import 'acceso_screen.dart';
import 'voucher_qr_screen.dart';

class ConfirmarReservaScreen extends StatefulWidget {
  final ServicioItem alojamiento;
  final RoomOptionItem habitacion;
  final QuoteBreakdown? cotizacion;
  final String fechaInicio, fechaFin;
  final int adultos, ninos, cantidadHabitaciones;

  const ConfirmarReservaScreen({
    super.key, required this.alojamiento, required this.habitacion, this.cotizacion,
    required this.fechaInicio, required this.fechaFin, required this.adultos,
    required this.ninos, required this.cantidadHabitaciones,
  });

  @override
  State<ConfirmarReservaScreen> createState() => _ConfirmarReservaScreenState();
}

class _ConfirmarReservaScreenState extends State<ConfirmarReservaScreen> {
  final _formKey = GlobalKey<FormState>();
  final String _idempotencyKey = const Uuid().v4(); // Una vez al abrir la pantalla (§5.1)
  final _nombreCtrl = TextEditingController(), _correoCtrl = TextEditingController();
  final _documentoCtrl = TextEditingController(), _telefonoCtrl = TextEditingController();
  final _nombreFocus = FocusNode(), _correoFocus = FocusNode();
  final _documentoFocus = FocusNode(), _telefonoFocus = FocusNode();

  String _tipoDocumento = 'CEDULA';
  String _formaPago = 'TARJETA_CREDITO';
  QuoteBreakdown? _cotizacionActiva;
  bool _precioReconfirmado = false;
  bool _enviando = false;
  String? _errorServidor;
  Map<String, String> _erroresCampo = {};

  @override
  void initState() {
    super.initState();
    _cotizacionActiva = widget.cotizacion;
    _cargarDatosPerfilEnFormulario();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<AppStateProvider>().sincronizarPerfilCliente();
      if (mounted) setState(_cargarDatosPerfilEnFormulario);
    });
  }

  void _cargarDatosPerfilEnFormulario() {
    final s = context.read<AppStateProvider>();
    if (_nombreCtrl.text.isEmpty && s.usuarioNombre != null) _nombreCtrl.text = s.usuarioNombre!;
    if (_correoCtrl.text.isEmpty && s.usuarioCorreo != null) _correoCtrl.text = s.usuarioCorreo!;
    if (_documentoCtrl.text.isEmpty && s.usuarioIdentificacion != null) _documentoCtrl.text = s.usuarioIdentificacion!;
    if (_telefonoCtrl.text.isEmpty && s.usuarioTelefono != null) _telefonoCtrl.text = s.usuarioTelefono!;
    _tipoDocumento = s.usuarioTipoDocumento;
  }

  @override
  void dispose() {
    for (final c in [_nombreCtrl, _correoCtrl, _documentoCtrl, _telefonoCtrl]) { c.dispose(); }
    for (final f in [_nombreFocus, _correoFocus, _documentoFocus, _telefonoFocus]) { f.dispose(); }
    super.dispose();
  }

  void _enfocarPrimerError() {
    if (LuxeValidators.validarNombreCompleto(_nombreCtrl.text) != null || _erroresCampo.containsKey('nombreCompleto')) {
      _nombreFocus.requestFocus();
    } else if (LuxeValidators.validarCorreo(_correoCtrl.text) != null || _erroresCampo.containsKey('email')) {
      _correoFocus.requestFocus();
    } else if (LuxeValidators.validarDocumentoPorTipo(_tipoDocumento, _documentoCtrl.text) != null || _erroresCampo.containsKey('identificacion')) {
      _documentoFocus.requestFocus();
    } else {
      _telefonoFocus.requestFocus();
    }
  }

  Future<void> _confirmarReserva() async {
    if (_enviando) return;
    setState(() { _errorServidor = null; _erroresCampo = {}; });
    if (!_formKey.currentState!.validate()) return _enfocarPrimerError();

    final appState = context.read<AppStateProvider>();
    if (!appState.tieneSesionValida) {
      final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AccesoScreen()));
      if (ok != true || !mounted) return;
      _cargarDatosPerfilEnFormulario();
    }

    setState(() => _enviando = true);
    await appState.guardarDatosCliente(
      nombre: _nombreCtrl.text.trim(),
      correo: _correoCtrl.text.trim().toLowerCase(),
      telefono: _telefonoCtrl.text.trim(),
      identificacion: _documentoCtrl.text.trim(),
      tipoDocumento: _tipoDocumento,
    );

    final payload = <String, dynamic>{
      'alojamientoId': widget.alojamiento.id,
      'tipoHabitacionCodigo': widget.habitacion.codigo,
      'planTarifaCodigo': widget.habitacion.planTarifaCodigo,
      'fechaInicio': widget.fechaInicio,
      'fechaFin': widget.fechaFin,
      'cantidadHabitaciones': widget.cantidadHabitaciones,
      'ocupantes': {'adultos': widget.adultos, 'ninos': widget.ninos},
      'saga_id': _idempotencyKey,
      if (_cotizacionActiva?.cotizacionId.isNotEmpty == true) 'cotizacionId': _cotizacionActiva!.cotizacionId,
      if (_cotizacionActiva?.total != null && !_precioReconfirmado) 'totalPagar': _cotizacionActiva!.total,
      'currency': 'USD',
      'payment_method': _formaPago,
      'huespedTitular': {
        'nombreCompleto': _nombreCtrl.text.trim(),
        'tipoDocumento': _tipoDocumento,
        'identificacion': _documentoCtrl.text.trim(),
        'email': _correoCtrl.text.trim().toLowerCase(),
        'telefono': _telefonoCtrl.text.trim(),
        'nacionalidad': 'Ecuatoriana',
      },
    };

    try {
      final reserva = await ApiService.crearReserva(payload, idempotencyKey: _idempotencyKey, token: appState.token!);
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => VoucherQrScreen(reserva: reserva)));
    } on ApiException catch (e) {
      if (mounted) await _manejarErrorApi(e);
    } on TimeoutException {
      if (mounted) setState(() => _errorServidor = 'Tiempo agotado (45 s). Reintenta: se reutilizará la misma Idempotency-Key.');
    } catch (_) {
      if (mounted) setState(() => _errorServidor = 'Sin conexión. Reintenta: se reutilizará la misma Idempotency-Key.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _manejarErrorApi(ApiException e) async {
    final appState = context.read<AppStateProvider>();
    if (e.status == 401) {
      await appState.cerrarSesion();
      if (mounted) await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AccesoScreen()));
      return;
    }
    if (e.status == 404) return setState(() => _errorServidor = 'Este alojamiento ya no está disponible');
    if (e.status == 409) {
      if (e.code == 'OUT_OF_STOCK' || e.code == 'ROOM_NO_LONGER_AVAILABLE') {
        setState(() => _errorServidor = 'Alguien reservó la última habitación.');
        if (mounted) Navigator.pop(context, true);
        return;
      }
      if (e.code == 'PRICE_MISMATCH' || e.code == 'QUOTE_EXPIRED') {
        try {
          final nueva = await ApiService.cotizarEstancia(
            alojamientoId: widget.alojamiento.id, tipoHabitacionCodigo: widget.habitacion.codigo,
            fechaInicio: widget.fechaInicio, fechaFin: widget.fechaFin,
            cantidadHabitaciones: widget.cantidadHabitaciones, planTarifaCodigo: widget.habitacion.planTarifaCodigo,
          );
          if (mounted) {
            setState(() {
              _cotizacionActiva = nueva;
              _precioReconfirmado = true;
              _errorServidor = 'El precio se actualizó a US\$ ${nueva.total}. Confírmalo para continuar (no se realizó cobro).';
            });
          }
        } catch (_) {
          setState(() { _precioReconfirmado = true; _errorServidor = e.detail; });
        }
        return;
      }
      if (e.code == 'IDEMPOTENCY_IN_PROGRESS') {
        setState(() => _errorServidor = 'Estamos procesando tu reserva.');
        await Future.delayed(Duration(seconds: e.retryAfterSeconds ?? 2));
        if (mounted) { setState(() => _enviando = false); await _confirmarReserva(); }
        return;
      }
    }
    if (e.status == 422) {
      final map = <String, String>{};
      for (final f in e.fieldErrors) {
        if (f.field.contains('identificacion')) map['identificacion'] = f.message;
        if (f.field.contains('email')) map['email'] = f.message;
        if (f.field.contains('nombre')) map['nombreCompleto'] = f.message;
        if (f.field.contains('telefono')) map['telefono'] = f.message;
      }
      if (e.code == 'INVALID_DOCUMENT') map['identificacion'] = e.detail;
      setState(() { _erroresCampo = map; _errorServidor = e.detail; });
      _formKey.currentState?.validate();
      return _enfocarPrimerError();
    }
    if (e.status == 429) return setState(() => _errorServidor = 'Espera ${e.retryAfterSeconds ?? 5} s antes de reintentar.');
    setState(() => _errorServidor = e.detail);
  }

  @override
  Widget build(BuildContext context) {
    final noches = LuxeValidators.calcularNoches(widget.fechaInicio, widget.fechaFin);
    final esNum = _tipoDocumento == 'CEDULA' || _tipoDocumento == 'RUC';
    final maxDoc = _tipoDocumento == 'CEDULA' ? 10 : (_tipoDocumento == 'RUC' ? 13 : 15);

    return Scaffold(
      appBar: AppBar(title: const Text('Confirmar Reserva')),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            LuxeUI.resumenReservaCard(
              alojamientoNombre: widget.alojamiento.nombre, habitacionNombre: widget.habitacion.nombre,
              cantidadHabitaciones: widget.cantidadHabitaciones, fechaInicio: widget.fechaInicio,
              fechaFin: widget.fechaFin, noches: noches, totalCotizado: _cotizacionActiva?.total,
            ),
            const SizedBox(height: 12),
            LuxeUI.sectionTitle('Datos del Huésped Titular', icon: Icons.verified_user_outlined, subtitle: 'Autocompletados de tu cuenta registrada'),
            TextFormField(
              controller: _nombreCtrl, focusNode: _nombreFocus,
              decoration: InputDecoration(labelText: 'Nombre completo', prefixIcon: const Icon(Icons.person_outline), errorText: _erroresCampo['nombreCompleto']),
              validator: (v) => _erroresCampo['nombreCompleto'] ?? LuxeValidators.validarNombreCompleto(v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _correoCtrl, focusNode: _correoFocus, keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: 'Correo electrónico', prefixIcon: const Icon(Icons.email_outlined), errorText: _erroresCampo['email']),
              validator: (v) => _erroresCampo['email'] ?? LuxeValidators.validarCorreo(v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _tipoDocumento,
              decoration: const InputDecoration(labelText: 'Tipo de documento', prefixIcon: Icon(Icons.assignment_ind_outlined)),
              items: const [
                DropdownMenuItem(value: 'CEDULA', child: Text('Cédula (10 dígitos numéricos - SRI)')),
                DropdownMenuItem(value: 'RUC', child: Text('RUC (13 dígitos numéricos - 001)')),
                DropdownMenuItem(value: 'PASAPORTE', child: Text('Pasaporte (6-15 alfanuméricos)')),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  _tipoDocumento = v;
                  if (v != 'PASAPORTE') _documentoCtrl.text = _documentoCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
                });
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _documentoCtrl, focusNode: _documentoFocus,
              keyboardType: esNum ? TextInputType.number : TextInputType.text,
              inputFormatters: [
                if (esNum) FilteringTextInputFormatter.digitsOnly else FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                LengthLimitingTextInputFormatter(maxDoc),
              ],
              decoration: InputDecoration(
                labelText: esNum ? 'Número de documento (solo números)' : 'Número de pasaporte',
                prefixIcon: const Icon(Icons.badge_outlined), errorText: _erroresCampo['identificacion'],
              ),
              validator: (v) => _erroresCampo['identificacion'] ?? LuxeValidators.validarDocumentoPorTipo(_tipoDocumento, v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _telefonoCtrl, focusNode: _telefonoFocus, keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              decoration: InputDecoration(
                labelText: 'Teléfono móvil (10 dígitos numéricos)',
                prefixIcon: const Icon(Icons.phone_android_outlined), errorText: _erroresCampo['telefono'],
              ),
              validator: (v) => _erroresCampo['telefono'] ?? LuxeValidators.validarTelefono(v),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _formaPago,
              decoration: const InputDecoration(labelText: 'Forma de pago', prefixIcon: Icon(Icons.credit_card_outlined)),
              items: const [
                DropdownMenuItem(value: 'TARJETA_CREDITO', child: Text('Tarjeta de Crédito / Débito')),
                DropdownMenuItem(value: 'TRANSFERENCIA', child: Text('Transferencia Bancaria')),
              ],
              onChanged: (v) => v != null ? setState(() => _formaPago = v) : null,
            ),
            if (_errorServidor != null)
              Padding(padding: const EdgeInsets.only(top: 12), child: Text(_errorServidor!, style: const TextStyle(color: LuxeUI.crimson, fontWeight: FontWeight.w600))),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _enviando ? null : _confirmarReserva,
              icon: const Icon(Icons.lock_outline, size: 18),
              label: Text(_enviando ? 'Procesando Reserva...' : 'Confirmar Reserva'),
            ),
          ],
        ),
      ),
    );
  }
}
