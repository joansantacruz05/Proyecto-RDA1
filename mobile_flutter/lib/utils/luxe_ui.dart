import 'package:flutter/material.dart';
import '../models/json_utils.dart';
import '../models/servicio_item.dart';

class LuxeUI {
  static const Color navy = Color(0xFF0F172A);
  static const Color slate = Color(0xFF1E293B);
  static const Color gold = Color(0xFFC59B27);
  static const Color goldLight = Color(0xFFFDF8E7);
  static const Color bgLight = Color(0xFFF4F6F9);
  static const Color emerald = Color(0xFF059669);
  static const Color emeraldBg = Color(0xFFECFDF5);
  static const Color crimson = Color(0xFFDC2626);
  static const Color crimsonBg = Color(0xFFFEF2F2);

  static ThemeData get theme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: bgLight,
      colorScheme: ColorScheme.fromSeed(
        seedColor: navy,
        primary: navy,
        secondary: gold,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: navy, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: crimson, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  static Widget placeholderHotel({double height = 190}) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [navy, slate],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.villa_outlined, size: 52, color: gold),
      ),
    );
  }

  static Widget badge({
    required String text,
    required Color fg,
    required Color bg,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  static Widget sectionTitle(String title, {IconData? icon, String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: [
          if (icon != null) ...[
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: goldLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: gold),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: navy,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget priceRow(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 15 : 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              color: color ?? (bold ? navy : const Color(0xFF475569)),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 17 : 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? (bold ? navy : const Color(0xFF1E293B)),
            ),
          ),
        ],
      ),
    );
  }

  static Widget contadorRow(
    String label,
    IconData icon,
    int val,
    int min,
    int max,
    ValueChanged<int> onChg,
  ) {
    return Row(
      children: [
        Icon(icon, size: 18, color: gold),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
        IconButton(onPressed: val > min ? () => onChg(val - 1) : null, icon: const Icon(Icons.remove_circle_outline)),
        SizedBox(width: 24, child: Text('$val', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
        IconButton(onPressed: val < max ? () => onChg(val + 1) : null, icon: const Icon(Icons.add_circle_outline)),
      ],
    );
  }

  static Widget resumenReservaCard({
    required String alojamientoNombre,
    required String habitacionNombre,
    required int cantidadHabitaciones,
    required String fechaInicio,
    required String fechaFin,
    required int noches,
    String? totalCotizado,
  }) {
    return Card(
      color: navy,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              alojamientoNombre,
              style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '$habitacionNombre x$cantidadHabitaciones · $fechaInicio → $fechaFin ($noches noches)',
              style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
            ),
            if (totalCotizado != null) ...[
              const Divider(color: Color(0xFF334155), height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Total Garantizado', style: TextStyle(color: gold, fontWeight: FontWeight.w700)),
                  Text('US\$ $totalCotizado', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  static Widget bannerBienvenida({
    String? nombre,
    required int total,
    required VoidCallback onAcceso,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [navy, slate],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre != null ? 'Hola, $nombre' : 'Alojamientos Exclusivos',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$total propiedades verificadas en Ecuador · Tarifas USD',
                  style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (nombre == null)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: gold,
                side: const BorderSide(color: gold),
              ),
              onPressed: onAcceso,
              child: const Text('Ingresar'),
            )
          else
            badge(
              text: 'Activo',
              fg: gold,
              bg: const Color(0x33C59B27),
              icon: Icons.verified_user_outlined,
            ),
        ],
      ),
    );
  }

  static Widget alojamientoCard({
    required ServicioItem item,
    required VoidCallback onTap,
  }) {
    final hayCupo = item.cuposDisponibles == null || item.cuposDisponibles! > 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: item.imagenUrl != null
                      ? Image.network(
                          item.imagenUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => placeholderHotel(),
                        )
                      : placeholderHotel(),
                ),
                if (item.ciudad != null)
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: badge(
                      text: item.ciudad!,
                      fg: Colors.white,
                      bg: const Color(0xCC0F172A),
                      icon: Icons.location_on,
                    ),
                  ),
                if (item.calificacion != null || item.estrellas != null)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: badge(
                      text: item.calificacion != null
                          ? '★ ${item.calificacion!.toStringAsFixed(1)}'
                          : '★' * item.estrellas!.clamp(1, 5),
                      fg: navy,
                      bg: goldLight,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.nombre,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: navy,
                    ),
                  ),
                  if (item.tipo != null) ...[
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        const Icon(Icons.bed_outlined, size: 16, color: Color(0xFF64748B)),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.tipo!,
                            style: const TextStyle(color: Color(0xFF475569), fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.precio != null
                            ? 'Desde ${formatUsd(item.precio)} / noche'
                            : 'Precio no disponible',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: navy,
                        ),
                      ),
                      if (item.cuposDisponibles != null)
                        badge(
                          text: hayCupo
                              ? '${item.cuposDisponibles} hab. disponibles'
                              : 'Agotado',
                          fg: hayCupo ? emerald : crimson,
                          bg: hayCupo ? emeraldBg : crimsonBg,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
