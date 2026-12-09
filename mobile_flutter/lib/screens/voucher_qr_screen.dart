import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/reserva_item.dart';
import '../utils/luxe_ui.dart';

class VoucherQrScreen extends StatelessWidget {
  final ReservaItem reserva;

  const VoucherQrScreen({super.key, required this.reserva});

  @override
  Widget build(BuildContext context) {
    final qrPayload = 'BOOKING-RESERVA:${reserva.codigoReserva}';

    return Scaffold(
      appBar: AppBar(title: const Text('Voucher Digital QR')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                  color: LuxeUI.navy,
                  child: Column(
                    children: [
                      const Icon(Icons.verified_rounded, color: LuxeUI.gold, size: 42),
                      const SizedBox(height: 6),
                      Text(
                        'Reserva ${reserva.estadoEtiqueta}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reserva.alojamientoNombre,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: QrImageView(
                          data: qrPayload,
                          version: QrVersions.auto,
                          size: 210,
                        ),
                      ),
                      const SizedBox(height: 12),
                      SelectableText(
                        reserva.codigoReserva,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                          color: LuxeUI.navy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: reserva.codigoReserva));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Código de reserva copiado al portapapeles'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 17),
                        label: const Text('Copiar código'),
                      ),
                      const Divider(height: 28),
                      LuxeUI.priceRow('Alojamiento', reserva.alojamientoNombre),
                      LuxeUI.priceRow('Habitación', reserva.habitacionNombre ?? reserva.tipoHabitacionCodigo),
                      LuxeUI.priceRow('Habitaciones', '${reserva.cantidadHabitaciones}'),
                      LuxeUI.priceRow('Check-in', '${reserva.fechaEntrada} (${reserva.horaCheckIn})'),
                      LuxeUI.priceRow('Check-out', '${reserva.fechaSalida} (${reserva.horaCheckOut})'),
                      LuxeUI.priceRow('Estancia', '${reserva.noches} noches'),
                      LuxeUI.priceRow('Estado', reserva.estadoEtiqueta),
                      if (reserva.subtotal != null)
                        LuxeUI.priceRow('Subtotal', 'US\$ ${reserva.subtotal}'),
                      if (reserva.iva != null)
                        LuxeUI.priceRow('IVA (15%)', 'US\$ ${reserva.iva}'),
                      if (reserva.tasaMunicipal != null)
                        LuxeUI.priceRow('Tasa municipal', 'US\$ ${reserva.tasaMunicipal}'),
                      const Divider(height: 20),
                      LuxeUI.priceRow(
                        'Total Pagado',
                        reserva.total != null ? 'US\$ ${reserva.total}' : 'Precio no disponible',
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
            icon: const Icon(Icons.home_outlined),
            label: const Text('Volver al Catálogo'),
          ),
        ],
      ),
    );
  }
}
