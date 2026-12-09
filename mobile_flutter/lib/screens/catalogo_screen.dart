import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_state_provider.dart';
import '../utils/luxe_ui.dart';
import 'acceso_screen.dart';
import 'detalle_screen.dart';
import 'mis_reservas_screen.dart';

class CatalogoScreen extends StatefulWidget {
  const CatalogoScreen({super.key});

  @override
  State<CatalogoScreen> createState() => _CatalogoScreenState();
}

class _CatalogoScreenState extends State<CatalogoScreen> {
  Timer? _sondeo;
  bool _enCurso = false;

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
    if (_enCurso || !mounted) return;
    _enCurso = true;
    try {
      await context.read<AppStateProvider>().cargarCatalogo(silencioso: silencioso);
    } finally {
      _enCurso = false;
    }
  }

  Future<void> _abrirMisReservas() async {
    final appState = context.read<AppStateProvider>();
    if (!appState.tieneSesionValida) {
      final ok = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const AccesoScreen()),
      );
      if (ok != true || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MisReservasScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final items = state.catalogo;
    final cargando = state.cargandoCatalogo;
    final error = state.errorCatalogo;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.diamond_outlined, color: LuxeUI.gold, size: 22),
            SizedBox(width: 8),
            Text('LuxeStays'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: LuxeUI.slate,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 38),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _abrirMisReservas,
              icon: const Icon(Icons.luggage_outlined, size: 18, color: LuxeUI.gold),
              label: const Text('Mis Reservas', style: TextStyle(fontSize: 13)),
            ),
          ),
        ],
      ),
      body: cargando && items.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _cargar(silencioso: false),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                itemCount: items.isEmpty ? 1 : items.length + 1,
                itemBuilder: (context, index) {
                  if (items.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
                      child: Column(
                        children: [
                          Icon(
                            error != null ? Icons.cloud_off_outlined : Icons.inventory_2_outlined,
                            size: 56,
                            color: Colors.grey.shade600,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            error ?? 'No hay servicios disponibles',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _cargar(silencioso: false),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    );
                  }
                  if (index == 0) {
                    return LuxeUI.bannerBienvenida(
                      nombre: state.usuarioNombre,
                      total: items.length,
                      onAcceso: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AccesoScreen()),
                      ),
                    );
                  }
                  final item = items[index - 1];
                  return LuxeUI.alojamientoCard(
                    item: item,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetalleScreen(alojamientoBase: item),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
    );
  }
}
