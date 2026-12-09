import 'json_utils.dart';

class ReservaItem {
  final String id;
  final String orderId;
  final String? externalOrderId;
  final String codigoReserva;
  final String alojamientoId;
  final String alojamientoNombre;
  final String? habitacionNombre;
  final String tipoHabitacionCodigo;
  final String fechaEntrada;
  final String fechaSalida;
  final int noches;
  final int cantidadHabitaciones;
  final String estado; // PENDING, CONFIRMED, CHECKED_IN, CHECKED_OUT, CANCELLED
  final String? subtotal;
  final String? iva;
  final String? tasaMunicipal;
  final String? total;
  final String horaCheckIn;
  final String horaCheckOut;
  final String? titularNombre;
  final String? titularEmail;
  final String? titularTelefono;
  final String? titularIdentificacion;

  const ReservaItem({
    required this.id,
    required this.orderId,
    this.externalOrderId,
    required this.codigoReserva,
    required this.alojamientoId,
    required this.alojamientoNombre,
    this.habitacionNombre,
    required this.tipoHabitacionCodigo,
    required this.fechaEntrada,
    required this.fechaSalida,
    required this.noches,
    this.cantidadHabitaciones = 1,
    required this.estado,
    this.subtotal,
    this.iva,
    this.tasaMunicipal,
    this.total,
    this.horaCheckIn = '14:00',
    this.horaCheckOut = '11:00',
    this.titularNombre,
    this.titularEmail,
    this.titularTelefono,
    this.titularIdentificacion,
  });

  /// Traducción oficial de estados en español para chips de Mis Reservas.
  /// Un estado desconocido se muestra tal cual.
  String get estadoEtiqueta {
    switch (estado.toUpperCase()) {
      case 'PENDING':
        return 'Pendiente';
      case 'CONFIRMED':
        return 'Confirmada';
      case 'CHECKED_IN':
        return 'Hospedado';
      case 'CHECKED_OUT':
        return 'Finalizada';
      case 'CANCELLED':
        return 'Cancelada';
      default:
        return estado;
    }
  }

  /// Regla de cancelación en LuxeStays:
  /// El botón se muestra mientras la reserva esté en PENDING o CONFIRMED.
  /// Se oculta en CANCELLED, CHECKED_IN y CHECKED_OUT.
  bool get puedeMostrarseCancelar {
    final st = estado.toUpperCase();
    return st == 'PENDING' || st == 'CONFIRMED';
  }

  /// Calcula el porcentaje estimado de penalidad según la política del backend:
  /// > 48 h antes del check-in (14:00 Guayaquil): 0% penalidad (100% reembolso)
  /// 24 h a 48 h: 50% penalidad (50% reembolso)
  /// < 24 h: 100% penalidad (0% reembolso)
  int calcularPenalidadEstimada({DateTime? ahoraUtc}) {
    final cleanDate = fechaEntrada.split('T').first;
    final checkInInstant = DateTime.tryParse('${cleanDate}T14:00:00-05:00');
    if (checkInInstant == null) return 0;
    final now = ahoraUtc ?? DateTime.now().toUtc();
    final horasRestantes = checkInInstant.difference(now).inMinutes / 60.0;
    if (horasRestantes > 48) return 0;
    if (horasRestantes >= 24) return 50;
    return 100;
  }

  ReservaItem copyWith({String? estado}) {
    return ReservaItem(
      id: id,
      orderId: orderId,
      externalOrderId: externalOrderId,
      codigoReserva: codigoReserva,
      alojamientoId: alojamientoId,
      alojamientoNombre: alojamientoNombre,
      habitacionNombre: habitacionNombre,
      tipoHabitacionCodigo: tipoHabitacionCodigo,
      fechaEntrada: fechaEntrada,
      fechaSalida: fechaSalida,
      noches: noches,
      cantidadHabitaciones: cantidadHabitaciones,
      estado: estado ?? this.estado,
      subtotal: subtotal,
      iva: iva,
      tasaMunicipal: tasaMunicipal,
      total: total,
      horaCheckIn: horaCheckIn,
      horaCheckOut: horaCheckOut,
      titularNombre: titularNombre,
      titularEmail: titularEmail,
      titularTelefono: titularTelefono,
      titularIdentificacion: titularIdentificacion,
    );
  }

  factory ReservaItem.fromJson(Map<String, dynamic> json) {
    final orderId = firstString(json, const [
          'orderId',
          'ordenId',
          'reservation_id',
          'reservationId',
          'id',
          'reservaId',
        ]) ??
        '';
    final id = firstString(json, const ['id', 'reservaId', 'orderId', 'ordenId']) ?? orderId;
    final extId = firstString(json, const ['externalOrderId', 'external_order_id']);
    final codigo = firstString(json, const [
          'codigoReserva',
          'localizador',
          'externalOrderId',
          'external_order_id',
          'ordenId',
          'orderId',
          'id',
        ]) ??
        orderId;

    String rawIn = firstString(json, const [
          'checkinFecha',
          'fechaEntrada',
          'fechaInicio',
          'checkin',
        ]) ??
        '';
    String rawOut = firstString(json, const [
          'checkoutFecha',
          'fechaSalida',
          'fechaFin',
          'checkout',
        ]) ??
        '';
    rawIn = rawIn.split('T').first;
    rawOut = rawOut.split('T').first;

    int noches = toInt(json['noches']) ?? 1;
    if (json['noches'] == null && rawIn.length == 10 && rawOut.length == 10) {
      final d1 = DateTime.tryParse('${rawIn}T00:00:00Z');
      final d2 = DateTime.tryParse('${rawOut}T00:00:00Z');
      if (d1 != null && d2 != null) {
        final diff = d2.difference(d1).inDays;
        if (diff > 0) noches = diff;
      }
    }

    // Normalizar estado desde estado canónico o desde estadoId/flags de base de datos
    String? st = firstString(json, const ['estado', 'status']);
    final estadoId = firstString(json, const ['estadoId']);
    final checkinRealizado = json['checkinRealizado'] == true;
    final checkoutRealizado = json['checkoutRealizado'] == true;

    if (st == null || st.startsWith('EST-')) {
      if (estadoId == 'EST-003') {
        st = 'CANCELLED';
      } else if (checkoutRealizado || estadoId == 'EST-004' || estadoId == 'EST-005') {
        st = 'CHECKED_OUT';
      } else if (checkinRealizado) {
        st = 'CHECKED_IN';
      } else if (estadoId == 'EST-002') {
        st = 'CONFIRMED';
      } else if (estadoId == 'EST-001') {
        st = 'PENDING';
      }
    }
    st ??= 'CONFIRMED';

    final desglose = json['desgloseFiscal'] is Map
        ? Map<String, dynamic>.from(json['desgloseFiscal'] as Map)
        : const <String, dynamic>{};

    final titular = json['huespedTitular'] is Map
        ? Map<String, dynamic>.from(json['huespedTitular'] as Map)
        : const <String, dynamic>{};

    final totalDouble = toDouble(
      desglose['total'] ?? json['total'] ?? json['precioTotal'] ?? json['totalPagar'],
    );
    final subDouble = toDouble(desglose['subtotal'] ?? json['subtotal']);
    final ivaDouble = toDouble(desglose['iva'] ?? json['iva']);
    final tasaDouble = toDouble(desglose['tasaMunicipal'] ?? json['tasaMunicipal']);

    return ReservaItem(
      id: id,
      orderId: orderId.isNotEmpty ? orderId : id,
      externalOrderId: extId,
      codigoReserva: codigo,
      alojamientoId:
          firstString(json, const ['alojamientoId', 'accommodation_id']) ?? 'ALO-757',
      alojamientoNombre:
          firstString(json, const ['alojamientoNombre', 'hotelNombre', 'nombre']) ??
              'Alojamiento LuxeStays',
      habitacionNombre:
          firstString(json, const ['habitacionNombre', 'tipoHabitacion', 'habitacionAsignada']),
      tipoHabitacionCodigo:
          firstString(json, const ['tipoHabitacionCodigo', 'habitacionCodigo']) ??
              'SUITE_DELUXE',
      fechaEntrada: rawIn,
      fechaSalida: rawOut,
      noches: noches,
      cantidadHabitaciones: toInt(json['cantidadHabitaciones'] ?? json['rooms']) ?? 1,
      estado: st,
      subtotal: subDouble?.toStringAsFixed(2),
      iva: ivaDouble?.toStringAsFixed(2),
      tasaMunicipal: tasaDouble?.toStringAsFixed(2),
      total: totalDouble?.toStringAsFixed(2),
      horaCheckIn: firstString(json, const ['horaCheckIn']) ?? '14:00',
      horaCheckOut: firstString(json, const ['horaCheckOut']) ?? '11:00',
      titularNombre: firstString(titular, const ['nombreCompleto']) ??
          firstString(json, const ['clienteNombre', 'titularNombre']),
      titularEmail: firstString(titular, const ['email']) ??
          firstString(json, const ['clienteEmail', 'titularEmail']),
      titularTelefono: firstString(titular, const ['telefono']) ??
          firstString(json, const ['clienteTelefono', 'titularTelefono']),
      titularIdentificacion: firstString(titular, const ['identificacion']) ??
          firstString(json, const ['clienteIdentificacion', 'facturaIdentificacion']),
    );
  }
}
