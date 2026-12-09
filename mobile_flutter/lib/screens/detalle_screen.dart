import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/json_utils.dart';
import '../models/servicio_item.dart';
import '../providers/app_state_provider.dart';
import '../services/api_service.dart';
import '../utils/luxe_ui.dart';
import '../utils/validators.dart';
import 'acceso_screen.dart';
import 'confirmar_reserva_screen.dart';

class DetalleScreen extends StatefulWidget {
  final ServicioItem alojamientoBase;
  const DetalleScreen({super.key, required this.alojamientoBase});

  @override
  State<DetalleScreen> createState() => _DetalleScreenState();
}

class _DetalleScreenState extends State<DetalleScreen> {
  late ServicioItem _detalle;
  List<RoomOptionItem> _habitaciones = [];
  RoomOptionItem? _habSeleccionada;
  QuoteBreakdown? _cotizacion;

  late String _fechaInicio;
  late String _fechaFin;
  int _adultos = 2;
  int _ninos = 0;
  int _cantidadHabitaciones = 1;

  bool _cargandoDetalle = true;
  bool _cargandoCotizacion = false;
  String? _errorGeneral;
  String? _errorCotizacion;
  Timer? _countdownTimer;
  Duration? _tiempoRestanteTarifa;

  @override
  void initState() {
    super.initState();
    _detalle = widget.alojamientoBase;
    final p = LuxeValidators.hoyGuayaquil().split('-').map(int.parse).toList();
    final hoy = DateTime.utc(p[0], p[1], p[2]);
    _fechaInicio = LuxeValidators.formatIsoDate(hoy.add(const Duration(days: 1)));
    _fechaFin = LuxeValidators.formatIsoDate(hoy.add(const Duration(days: 3)));
    _cargarTodo();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _cargarTodo() async {
    setState(() { _cargandoDetalle = true; _errorGeneral = null; });
    try {
      final det = await ApiService.getDetalleAlojamiento(_detalle.id);
      if (!mounted) return;
      setState(() => _detalle = det);
      await _actualizarDisponibilidadYCotizar();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _errorGeneral = e.status == 404 ? 'Este alojamiento ya no está disponible' : e.detail);
      }
    } catch (_) {
      if (mounted) setState(() => _errorGeneral = 'No se pudo cargar el detalle. Reintenta.');
    } finally {
      if (mounted) setState(() => _cargandoDetalle = false);
    }
  }

  Future<void> _actualizarDisponibilidadYCotizar() async {
    setState(() { _cargandoCotizacion = true; _errorCotizacion = null; });
    try {
      var opciones = await ApiService.getDisponibilidadPorFechas(
        alojamientoId: _detalle.id,
        checkin: _fechaInicio,
        checkout: _fechaFin,
        adults: _adultos,
        rooms: _cantidadHabitaciones,
      );
      if (opciones.isEmpty) opciones = await ApiService.getHabitaciones(_detalle.id);
      if (!mounted) return;

      RoomOptionItem? elegida = opciones.cast<RoomOptionItem?>().firstWhere(
        (o) => o != null && o.codigo == _habSeleccionada?.codigo,
        orElse: () => null,
      );
      elegida ??= opciones.cast<RoomOptionItem?>().firstWhere(
        (o) => o != null && o.disponible,
        orElse: () => opciones.isNotEmpty ? opciones.first : null,
      );

      setState(() { _habitaciones = opciones; _habSeleccionada = elegida; });
      if (elegida != null && elegida.disponible) {
        await _cotizarConServidor(elegida);
      } else {
        setState(() => _cotizacion = null);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _cotizacion = null; _errorCotizacion = e.detail; });
    } catch (_) {
      if (mounted) setState(() { _cotizacion = null; _errorCotizacion = 'Error al consultar disponibilidad.'; });
    } finally {
      if (mounted) setState(() => _cargandoCotizacion = false);
    }
  }

  Future<void> _cotizarConServidor(RoomOptionItem room) async {
    try {
      final quote = await ApiService.cotizarEstancia(
        alojamientoId: _detalle.id,
        tipoHabitacionCodigo: room.codigo,
        fechaInicio: _fechaInicio,
        fechaFin: _fechaFin,
        cantidadHabitaciones: _cantidadHabitaciones,
        planTarifaCodigo: room.planTarifaCodigo,
      );
      if (!mounted) return;
      setState(() { _cotizacion = quote; _errorCotizacion = null; });
      _iniciarCuentaRegresiva(quote.tarifaValidaHasta);
    } on ApiException catch (e) {
      if (mounted) setState(() { _cotizacion = null; _errorCotizacion = e.detail; });
    }
  }

  void _iniciarCuentaRegresiva(DateTime? expiraEn) {
    _countdownTimer?.cancel();
    if (expiraEn == null) return setState(() => _tiempoRestanteTarifa = null);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      final diff = expiraEn.difference(DateTime.now());
      if (diff.isNegative) {
        t.cancel();
        if (_habSeleccionada != null) _cotizarConServidor(_habSeleccionada!);
      } else {
        setState(() => _tiempoRestanteTarifa = diff);
      }
    });
  }

  Future<void> _seleccionarFechas() async {
    final p = LuxeValidators.hoyGuayaquil().split('-').map(int.parse).toList();
    final hoy = DateTime(p[0], p[1], p[2]);
    final pIn = _fechaInicio.split('-').map(int.parse).toList();
    final pOut = _fechaFin.split('-').map(int.parse).toList();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: DateTime(pIn[0], pIn[1], pIn[2]), end: DateTime(pOut[0], pOut[1], pOut[2])),
    );
    if (picked == null) return;
    final fIn = LuxeValidators.formatIsoDate(picked.start);
    final fOut = LuxeValidators.formatIsoDate(picked.end);
    final err = LuxeValidators.validarRangoFechas(fIn, fOut);
    if (err != null) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    setState(() { _fechaInicio = fIn; _fechaFin = fOut; });
    await _actualizarDisponibilidadYCotizar();
  }

  Future<void> _irAConfirmar() async {
    final room = _habSeleccionada;
    if (room == null || !room.disponible) return;
    final appState = context.read<AppStateProvider>();
    if (!appState.tieneSesionValida) {
      final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AccesoScreen()));
      if (ok != true || !mounted) return;
    }
    if (!mounted) return;
    final recotizar = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ConfirmarReservaScreen(
          alojamiento: _detalle,
          habitacion: room,
          cotizacion: _cotizacion,
          fechaInicio: _fechaInicio,
          fechaFin: _fechaFin,
          adultos: _adultos,
          ninos: _ninos,
          cantidadHabitaciones: _cantidadHabitaciones,
        ),
      ),
    );
    if (recotizar == true && mounted) await _actualizarDisponibilidadYCotizar();
  }

  @override
  Widget build(BuildContext context) {
    final noches = LuxeValidators.calcularNoches(_fechaInicio, _fechaFin);
    final maxCap = (_habSeleccionada?.capacidadTotal ?? 4) * _cantidadHabitaciones;
    final maxRooms = (_habSeleccionada?.habitacionesRemanentes ?? 4).clamp(1, 20);

    return Scaffold(
      appBar: AppBar(title: Text(_detalle.nombre)),
      body: _cargandoDetalle
          ? const Center(child: CircularProgressIndicator())
          : _errorGeneral != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_errorGeneral!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _cargarTodo, child: const Text('Reintentar')),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: _detalle.imagenUrl != null
                          ? Image.network(_detalle.imagenUrl!, height: 200, width: double.infinity, fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => LuxeUI.placeholderHotel(height: 200))
                          : LuxeUI.placeholderHotel(height: 200),
                    ),
                    const SizedBox(height: 14),
                    Text(_detalle.nombre, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: LuxeUI.navy)),
                    if (_detalle.descripcion != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_detalle.descripcion!)),
                    const SizedBox(height: 10),
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      LuxeUI.badge(text: 'Check-in ${_detalle.horaCheckIn}', fg: LuxeUI.navy, bg: const Color(0xFFE2E8F0), icon: Icons.login),
                      LuxeUI.badge(text: 'Check-out ${_detalle.horaCheckOut}', fg: LuxeUI.navy, bg: const Color(0xFFE2E8F0), icon: Icons.logout),
                      ..._detalle.servicios.map((s) => LuxeUI.badge(text: s, fg: LuxeUI.navy, bg: LuxeUI.goldLight)),
                    ]),
                    if (_detalle.politicaCancelacion != null)
                      Padding(padding: const EdgeInsets.only(top: 8), child: Text('Política: ${_detalle.politicaCancelacion}', style: const TextStyle(fontSize: 12))),
                    const SizedBox(height: 14),
                    LuxeUI.sectionTitle('Estancia y Huéspedes', icon: Icons.calendar_month_outlined),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(children: [
                          Row(children: [
                            Expanded(child: Text('$_fechaInicio  →  $_fechaFin ($noches noches)', style: const TextStyle(fontWeight: FontWeight.w700))),
                            OutlinedButton.icon(onPressed: _seleccionarFechas, icon: const Icon(Icons.edit_calendar, size: 16), label: const Text('Fechas')),
                          ]),
                          const Divider(),
                          LuxeUI.contadorRow('Adultos', Icons.person_outline, _adultos, 1, (maxCap - _ninos).clamp(1, 20), (v) { setState(() => _adultos = v); _actualizarDisponibilidadYCotizar(); }),
                          LuxeUI.contadorRow('Niños', Icons.child_care_outlined, _ninos, 0, (maxCap - _adultos).clamp(0, 20), (v) { setState(() => _ninos = v); _actualizarDisponibilidadYCotizar(); }),
                          LuxeUI.contadorRow('Habitaciones', Icons.meeting_room_outlined, _cantidadHabitaciones, 1, maxRooms, (v) { setState(() => _cantidadHabitaciones = v); _actualizarDisponibilidadYCotizar(); }),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    LuxeUI.sectionTitle('Habitaciones Disponibles', icon: Icons.king_bed_outlined),
                    ..._habitaciones.map((r) => Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: RadioListTile<String>(
                            value: r.codigo,
                            groupValue: _habSeleccionada?.codigo,
                            onChanged: r.disponible ? (_) { setState(() => _habSeleccionada = r); _cotizarConServidor(r); } : null,
                            title: Text('${r.nombre} · ${formatUsd(r.precioPorNoche)}/noche', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(!r.disponible
                                ? 'Sin cupo disponible'
                                : (r.pocasDisponibles ? '¡Pocas disponibles! (${r.habitacionesRemanentes}) · Cap: ${r.capacidadTotal} pers.' : 'Disponibles: ${r.habitacionesRemanentes ?? "-"} · Cap: ${r.capacidadTotal} pers.')),
                          ),
                        )),
                    if (_cargandoCotizacion) const Center(child: CircularProgressIndicator())
                    else if (_errorCotizacion != null) Text(_errorCotizacion!, style: const TextStyle(color: LuxeUI.crimson))
                    else if (_cotizacion != null)
                      Card(
                        color: const Color(0xFFFDFBF7),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            LuxeUI.priceRow('Hospedaje ($noches noches)', 'US\$ ${_cotizacion!.subtotal}'),
                            LuxeUI.priceRow('IVA (15%)', 'US\$ ${_cotizacion!.iva}'),
                            LuxeUI.priceRow('Tasa municipal', 'US\$ ${_cotizacion!.tasaMunicipal}'),
                            const Divider(),
                            LuxeUI.priceRow('Total cotizado', 'US\$ ${_cotizacion!.total}', bold: true),
                            if (_tiempoRestanteTarifa != null)
                              Text('Tarifa garantizada por ${_tiempoRestanteTarifa!.inMinutes}:${(_tiempoRestanteTarifa!.inSeconds % 60).toString().padLeft(2, '0')} min',
                                  style: const TextStyle(fontSize: 12, color: LuxeUI.gold, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: (_habSeleccionada?.disponible == true && !_cargandoCotizacion) ? _irAConfirmar : null,
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Continuar con la Reserva'),
                    ),
                  ],
                ),
    );
  }
}
