import '../config/api_config.dart';
import 'json_utils.dart';

class RoomOptionItem {
  final String id;
  final String codigo;
  final String nombre;
  final int capacidadAdultos;
  final int capacidadNinos;
  final double? precioPorNoche;
  final int? habitacionesRemanentes;
  final bool disponible;
  final String planTarifaCodigo;
  final String regimen;
  final String? tipoCamas;

  const RoomOptionItem({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.capacidadAdultos,
    required this.capacidadNinos,
    this.precioPorNoche,
    this.habitacionesRemanentes,
    required this.disponible,
    this.planTarifaCodigo = 'FLEX_BB',
    this.regimen = 'SOLO_HABITACION',
    this.tipoCamas,
  });

  int get capacidadTotal => capacidadAdultos + capacidadNinos;

  bool get pocasDisponibles =>
      disponible &&
      habitacionesRemanentes != null &&
      habitacionesRemanentes! > 0 &&
      habitacionesRemanentes! <= 3;

  factory RoomOptionItem.fromJson(Map<String, dynamic> json) {
    final codigo = firstString(json, const [
          'tipoHabitacionCodigo',
          'codigo',
          'room_type_code',
          'id',
        ]) ??
        'SUITE_DELUXE';
    final id = firstString(json, const ['id', 'habitacionId', 'codigo']) ?? codigo;
    final nombre = firstString(json, const ['nombre', 'name', 'tipoHabitacion']) ?? codigo;
    final capAdultos = toInt(json['capacidadAdultos'] ?? json['capacity_adults']) ?? 2;
    final capNinos = toInt(json['capacidadNinos'] ?? json['capacity_children']) ?? 0;
    final precio = toDouble(
      json['precioPorNoche'] ??
          json['precioNoche'] ??
          json['price_per_night'] ??
          json['precio'],
    );
    final remanentes = toInt(
      json['habitacionesRemanentes'] ??
          json['remanentes'] ??
          json['cantidadDisponible'] ??
          json['available_rooms'] ??
          json['cupo'] ??
          json['stockDisponible'] ??
          json['available'],
    );

    final rawDisp = json['estaDisponible'] ?? json['disponible'];
    final estado = firstString(json, const ['estado', 'status']);
    final activo = estado == null || estado.toLowerCase() == 'activo';
    final bool disp = rawDisp is bool
        ? (rawDisp && (remanentes == null || remanentes > 0))
        : (activo && (remanentes == null || remanentes > 0));

    return RoomOptionItem(
      id: id,
      codigo: codigo,
      nombre: nombre,
      capacidadAdultos: capAdultos < 1 ? 1 : capAdultos,
      capacidadNinos: capNinos < 0 ? 0 : capNinos,
      precioPorNoche: (precio != null && precio > 0) ? precio : null,
      habitacionesRemanentes: remanentes,
      disponible: disp,
      planTarifaCodigo:
          firstString(json, const ['planTarifaCodigo', 'rate_plan']) ?? 'FLEX_BB',
      regimen: firstString(json, const ['regimen']) ?? 'SOLO_HABITACION',
      tipoCamas: firstString(json, const ['tipoCamas', 'bed_type']),
    );
  }
}

class QuoteBreakdown {
  final String cotizacionId;
  final DateTime? tarifaValidaHasta;
  final int nochesEstancia;
  final String subtotal;
  final String iva;
  final String tasaMunicipal;
  final String total;
  final String moneda;
  final int? habitacionesRemanentes;
  final bool estaDisponible;

  const QuoteBreakdown({
    required this.cotizacionId,
    this.tarifaValidaHasta,
    required this.nochesEstancia,
    required this.subtotal,
    required this.iva,
    required this.tasaMunicipal,
    required this.total,
    this.moneda = 'USD',
    this.habitacionesRemanentes,
    this.estaDisponible = true,
  });

  factory QuoteBreakdown.fromJson(Map<String, dynamic> json) {
    final desglose = json['desglosePrecio'] is Map
        ? Map<String, dynamic>.from(json['desglosePrecio'] as Map)
        : (json['desgloseFiscal'] is Map
            ? Map<String, dynamic>.from(json['desgloseFiscal'] as Map)
            : <String, dynamic>{});

    final totalStr = firstString(desglose, const ['total']) ??
        firstString(json, const ['precioTotalCotizado', 'total']) ??
        '0.00';
    final subStr = firstString(desglose, const ['subtotal']) ?? totalStr;
    final ivaStr = firstString(desglose, const ['iva', 'ivaValor']) ?? '0.00';
    final tasaStr = firstString(desglose, const ['tasaMunicipal']) ?? '0.00';
    final validaStr = firstString(json, const ['tarifaValidaHasta', 'expires_at']);

    return QuoteBreakdown(
      cotizacionId: firstString(json, const ['cotizacionId', 'quote_id']) ?? '',
      tarifaValidaHasta: validaStr != null ? DateTime.tryParse(validaStr) : null,
      nochesEstancia: toInt(json['nochesEstancia'] ?? json['noches']) ?? 1,
      subtotal: subStr,
      iva: ivaStr,
      tasaMunicipal: tasaStr,
      total: totalStr,
      moneda: firstString(desglose, const ['moneda']) ??
          firstString(json, const ['currency', 'moneda']) ??
          'USD',
      habitacionesRemanentes: toInt(
        json['habitacionesRemanentes'] ?? json['remanentes'] ?? json['available_rooms'],
      ),
      estaDisponible: json['estaDisponible'] != false && json['disponible'] != false,
    );
  }
}

class ServicioItem {
  final String id;
  final String nombre;
  final String? descripcion;
  final String? ciudad;
  final String? direccion;
  final String? tipo;
  final int? estrellas;
  final double? calificacion;
  final double? precio; // null = "Precio no disponible" (NUNCA se inventa)
  final String? imagenUrl;
  final List<String> galeriaUrls;
  final int? cuposDisponibles;
  final String horaCheckIn;
  final String horaCheckOut;
  final String? politicaCancelacion;
  final List<String> servicios;
  final List<RoomOptionItem> habitaciones;

  const ServicioItem({
    required this.id,
    required this.nombre,
    this.descripcion,
    this.ciudad,
    this.direccion,
    this.tipo,
    this.estrellas,
    this.calificacion,
    this.precio,
    this.imagenUrl,
    this.galeriaUrls = const [],
    this.cuposDisponibles,
    this.horaCheckIn = '14:00',
    this.horaCheckOut = '11:00',
    this.politicaCancelacion,
    this.servicios = const [],
    this.habitaciones = const [],
  });

  factory ServicioItem.fromJson(Map<String, dynamic> json) {
    final id = firstString(json, const [
          'id',
          '_id',
          'alojamientoId',
          'alojamiento_id',
          'hotel_id',
          'codigo',
        ]) ??
        '';

    final precio = toDouble(
      json['precioPorNoche'] ??
          json['precio'] ??
          json['price'] ??
          json['precio_por_noche'] ??
          json['precioMinimo'] ??
          json['tarifa'],
    );

    final rawFoto = extractImageUrl(json);
    final imagenAbs = ApiConfig.resolveImageUrl(rawFoto);

    final galeria = <String>[];
    if (imagenAbs != null) galeria.add(imagenAbs);
    final rawList = json['photos'] ?? json['fotos'] ?? json['imagenes'];
    if (rawList is List) {
      for (final item in rawList) {
        final u = item is Map ? item['url']?.toString() : item?.toString();
        final resolved = ApiConfig.resolveImageUrl(u);
        if (resolved != null && !galeria.contains(resolved)) {
          galeria.add(resolved);
        }
      }
    }

    final serviciosList = <String>[];
    final fac = json['servicios'] ?? json['facilities'] ?? json['amenidades'];
    if (fac is List) {
      for (final f in fac) {
        final s = f is Map ? firstString(Map<String, dynamic>.from(f), const ['nombre', 'name']) : f?.toString();
        if (s != null && s.trim().isNotEmpty) serviciosList.add(s.trim());
      }
    }
    if (json['tienePiscina'] == true && !serviciosList.contains('Piscina')) {
      serviciosList.add('Piscina');
    }

    final rooms = <RoomOptionItem>[];
    final rawRooms = json['habitaciones'] ?? json['rooms'] ?? json['opciones'];
    if (rawRooms is List) {
      for (final r in rawRooms.whereType<Map>()) {
        rooms.add(RoomOptionItem.fromJson(Map<String, dynamic>.from(r)));
      }
    }

    final policies = json['policies'] is Map
        ? Map<String, dynamic>.from(json['policies'] as Map)
        : const <String, dynamic>{};

    final location = json['location'] is Map
        ? Map<String, dynamic>.from(json['location'] as Map)
        : const <String, dynamic>{};

    return ServicioItem(
      id: id,
      nombre: firstString(json, const ['nombre', 'name', 'titulo', 'title']) ??
          'Alojamiento sin nombre',
      descripcion: firstString(json, const ['descripcion', 'description']),
      ciudad: firstString(json, const ['destino', 'ciudad', 'city']) ??
          firstString(location, const ['city', 'ciudad']),
      direccion: firstString(json, const ['direccion', 'direccion_detallada', 'address']) ??
          firstString(location, const ['address']),
      tipo: firstString(json, const ['tipo', 'categoria', 'tipoCamas']),
      estrellas: toInt(json['estrellas'] ?? json['stars']),
      calificacion: toDouble(json['calificacion'] ?? json['rating'] ?? json['score']),
      precio: (precio != null && precio > 0) ? precio : null,
      imagenUrl: imagenAbs,
      galeriaUrls: galeria,
      cuposDisponibles: toInt(
        json['habitacionesDisponibles'] ??
            json['habitaciones_disponibles'] ??
            json['cupos_disponibles'] ??
            json['cupos'] ??
            json['stock'],
      ),
      horaCheckIn: firstString(json, const ['horaCheckIn', 'checkin_time']) ??
          firstString(policies, const ['checkin_time']) ??
          '14:00',
      horaCheckOut: firstString(json, const ['horaCheckOut', 'checkout_time']) ??
          firstString(policies, const ['checkout_time']) ??
          '11:00',
      politicaCancelacion:
          firstString(json, const ['politicaCancelacion', 'cancellationPolicy']) ??
              firstString(policies, const ['cancellation']),
      servicios: serviciosList,
      habitaciones: rooms,
    );
  }
}
