import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/reserva_item.dart';
import '../providers/app_state_provider.dart';
import '../services/api_service.dart';
import '../utils/luxe_ui.dart';
import 'acceso_screen.dart';
import 'voucher_qr_screen.dart';

class MisReservasScreen extends StatefulWidget {
  const MisReservasScreen({super.key});

  @override
  State<MisReservasScreen> createState() => _MisReservasScreenState();
}

class _MisReservasScreenState extends State<MisReservasScreen> {
  Timer? _sondeo;
  String? _cancelandoId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargar());
    _sondeo = Timer.periodic(
      const Duration(seconds: 12),
      (_) => _cargar(silencioso: true),
    );
  }

  @override
  void dispose() {
    _sondeo?.cancel();
    super.dispose();
  }

  Future<void> _cargar({bool silencioso = false}) async {
    if (!mounted) return;
    final state = context.read<AppStateProvider>();
    try {
      await state.cargarMisReservas(silencioso: silencioso);
    } on ApiException catch (e) {
      if (e.status == 401 && mounted) {
        final ok = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const AccesoScreen()),
        );
        if (ok == true && mounted) await state.cargarMisReservas();
      }
    }
  }

  Color _colorEstado(String estado) {
    switch (estado.toUpperCase()) {
      case 'CONFIRMED':
        return LuxeUI.emerald;
      case 'PENDING':
        return Colors.orange.shade800;
      case 'CHECKED_IN':
        return Colors.blue.shade700;
      case 'CHECKED_OUT':
        return Colors.teal.shade700;
      case 'CANCELLED':
        return LuxeUI.crimson;
      default:
        return Colors.grey.shade700;
    }
  }

  Future<void> _confirmarCancelacion(ReservaItem r) async {
    final penalidad = r.calcularPenalidadEstimada();
    final reembolso = 100 - penalidad;

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancelar reserva'),
        content: Text(
          '¿Deseas cancelar la reserva ${r.codigoReserva} en ${r.alojamientoNombre}?\n\n'
          'Política aplicable según anticipación al check-in (14:00 Guayaquil):\n'
          '• Penalidad estimada: $penalidad%\n'
          '• Reembolso estimado: $reembolso%\n\n'
          'El servidor confirmará el monto definitivo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar cancelación'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    setState(() => _cancelandoId = r.id);
    try {
      final resp = await context.read<AppStateProvider>().cancelarReservaEnVivo(
            reserva: r,
            motivo: 'Cancelación solicitada por el cliente desde la app móvil',
          );
      if (!mounted) return;
      final montoReemb = resp['montoReembolsado'] ?? '0.00';
      final porcPen = resp['penalidad'] ?? penalidad;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Reserva cancelada. Reembolso: US\$ $montoReemb (Penalidad: $porcPen%)',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401) {
        final ok = await Navigator.push<bool>(
          context,
          MaterialPageRoute(builder: (_) => const AccesoScreen()),
        );
        if (ok == true && mounted) await _confirmarCancelacion(r);
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.detail)));
    } finally {
      if (mounted) setState(() => _cancelandoId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final items = state.misReservas;
    final cargando = state.cargandoReservas;
    final error = state.errorReservas;

    return Scaffold(
      appBar: AppBar(title: const Text('Mis Reservas')),
      body: cargando && items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _cargar(silencioso: false),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: items.isEmpty ? 1 : items.length,
                itemBuilder: (context, index) {
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 64),
                      child: Column(
                        children: [
                          const Icon(Icons.event_busy_outlined, size: 52, color: Color(0xFF64748B)),
                          const SizedBox(height: 12),
                          Text(
                            error ?? 'No tienes reservas registradas en este momento.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            onPressed: () => _cargar(silencioso: false),
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    );
                  }

                  final r = items[index];
                  final cancelando = _cancelandoId == r.id;
                  final colorSt = _colorEstado(r.estado);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  r.alojamientoNombre,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16.5,
                                    color: LuxeUI.navy,
                                  ),
                                ),
                              ),
                              LuxeUI.badge(
                                text: r.estadoEtiqueta,
                                fg: Colors.white,
                                bg: colorSt,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Localizador: ${r.codigoReserva}',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: LuxeUI.gold),
                          ),
                          const SizedBox(height: 4),
                          Text('Habitación: ${r.habitacionNombre ?? r.tipoHabitacionCodigo}'),
                          Text('Estancia: ${r.fechaEntrada} → ${r.fechaSalida} (${r.noches} noches)'),
                          const SizedBox(height: 6),
                          Text(
                            r.total != null ? 'Total: US\$ ${r.total}' : 'Precio no disponible',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: LuxeUI.navy),
                          ),
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton.icon(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => VoucherQrScreen(reserva: r)),
                                  );
                                },
                                icon: const Icon(Icons.qr_code_2),
                                label: const Text('Ver Voucher QR'),
                              ),
                              if (r.puedeMostrarseCancelar) ...[
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: LuxeUI.crimson,
                                    side: const BorderSide(color: LuxeUI.crimson),
                                  ),
                                  onPressed: cancelando ? null : () => _confirmarCancelacion(r),
                                  child: Text(cancelando ? 'Cancelando...' : 'Cancelar'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
