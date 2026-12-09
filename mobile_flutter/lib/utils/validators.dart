// Validadores centralizados de formularios, documentos SRI y fechas en America/Guayaquil (UTC-5 fijo).
// Todas las reglas de la sección 4 del requerimiento viven en este archivo.

class LuxeValidators {
  static final RegExp _nombreRegex = RegExp(
    r"^[A-Za-zÁÉÍÓÚÜÑáéíóúüñ' \-]{3,80}$",
  );

  static final RegExp _emailRegex = RegExp(
    r'^[a-z0-9._%+\-]+@[a-z0-9.\-]+\.[a-z]{2,}$',
  );

  static final RegExp _phoneEcLocal = RegExp(r'^09\d{8}$');
  static final RegExp _phoneEcIntl = RegExp(r'^\+5939\d{8}$');
  static final RegExp _phoneIntl = RegExp(r'^\+?[1-9]\d{7,14}$');
  static final RegExp _pasaporteRegex = RegExp(r'^[A-Z0-9]{6,15}$');
  static final RegExp _isoDateRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Obtiene la fecha de "hoy" en America/Guayaquil (UTC-5 fijo, sin horario de verano)
  /// en formato YYYY-MM-DD.
  static String hoyGuayaquil({DateTime? nowUtc}) {
    final utc = (nowUtc ?? DateTime.now().toUtc());
    final gye = utc.subtract(const Duration(hours: 5));
    final y = gye.year.toString().padLeft(4, '0');
    final m = gye.month.toString().padLeft(2, '0');
    final d = gye.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Convierte un DateTime local de un DatePicker a YYYY-MM-DD usando solo year/month/day
  /// sin desplazamientos de zona horaria.
  static String formatIsoDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Calcula el número de noches entre dos cadenas YYYY-MM-DD en UTC puro.
  static int calcularNoches(String fechaInicio, String fechaFin) {
    if (!_isoDateRegex.hasMatch(fechaInicio) || !_isoDateRegex.hasMatch(fechaFin)) {
      return 0;
    }
    final pIn = fechaInicio.split('-').map(int.parse).toList();
    final pOut = fechaFin.split('-').map(int.parse).toList();
    final dIn = DateTime.utc(pIn[0], pIn[1], pIn[2]);
    final dOut = DateTime.utc(pOut[0], pOut[1], pOut[2]);
    return dOut.difference(dIn).inDays;
  }

  /// Nombre completo: 3 a 80 caracteres, solo letras con tildes y ñ, espacios, apóstrofe y guión.
  static String? validarNombreCompleto(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Ingresa el nombre completo del titular.';
    if (v.length < 3 || v.length > 80) {
      return 'El nombre debe tener entre 3 y 80 caracteres.';
    }
    if (!_nombreRegex.hasMatch(v)) {
      return 'Usa solo letras (con tildes y ñ), espacios, apóstrofe o guión.';
    }
    return null;
  }

  /// Correo: Formato válido, máximo 254 caracteres, en minúsculas.
  static String? validarCorreo(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Ingresa el correo electrónico.';
    if (v.length > 254) return 'El correo no puede superar 254 caracteres.';
    if (v != v.toLowerCase()) {
      return 'El correo debe escribirse en minúsculas.';
    }
    if (!_emailRegex.hasMatch(v)) {
      return 'Ingresa un correo electrónico con formato válido.';
    }
    return null;
  }

  /// Teléfono: Móvil de Ecuador 09XXXXXXXX o +5939XXXXXXXX, o internacional de 8 a 15 dígitos.
  static String? validarTelefono(String? value) {
    final v = (value ?? '').trim().replaceAll(' ', '');
    if (v.isEmpty) return 'Ingresa un número de teléfono.';
    if (_phoneEcLocal.hasMatch(v) || _phoneEcIntl.hasMatch(v)) {
      return null;
    }
    if (v.startsWith('09') || v.startsWith('+593')) {
      return 'Teléfono móvil de Ecuador inválido (usa 09XXXXXXXX o +5939XXXXXXXX).';
    }
    if (_phoneIntl.hasMatch(v)) {
      return null;
    }
    return 'Ingresa un móvil de Ecuador (09XXXXXXXX / +5939XXXXXXXX) o internacional (8-15 dígitos).';
  }

  /// Cédula de Ecuador: 10 dígitos, provincia 01 a 24 o 30, tercer dígito < 6, módulo 10.
  static String? validarCedula(String? value) {
    final v = (value ?? '').trim();
    if (!RegExp(r'^\d{10}$').hasMatch(v)) {
      return 'La cédula debe tener exactamente 10 dígitos numéricos.';
    }
    if (v == '9999999999') {
      return 'No se permite Consumidor Final; ingresa una cédula válida.';
    }
    final prov = int.parse(v.substring(0, 2));
    if (!((prov >= 1 && prov <= 24) || prov == 30)) {
      return 'Código de provincia inválido en la cédula (01 a 24 o 30).';
    }
    final tercer = int.parse(v[2]);
    if (tercer >= 6) {
      return 'El tercer dígito de la cédula debe ser menor a 6.';
    }
    final coef = [2, 1, 2, 1, 2, 1, 2, 1, 2];
    int suma = 0;
    for (int i = 0; i < 9; i++) {
      int prod = int.parse(v[i]) * coef[i];
      if (prod >= 10) prod -= 9;
      suma += prod;
    }
    final digitoVerificador = (10 - (suma % 10)) % 10;
    if (digitoVerificador != int.parse(v[9])) {
      return 'La cédula no supera la validación Módulo 10 del SRI.';
    }
    return null;
  }

  /// RUC: 13 dígitos que terminan en 001; en persona natural (3er dígito < 6), los 10 primeros son una cédula válida.
  static String? validarRuc(String? value) {
    final v = (value ?? '').trim();
    if (!RegExp(r'^\d{13}$').hasMatch(v)) {
      return 'El RUC debe tener exactamente 13 dígitos numéricos.';
    }
    if (v == '9999999999999') {
      return 'No se permite Consumidor Final; ingresa un RUC válido.';
    }
    if (!v.endsWith('001')) {
      return 'El RUC debe terminar en 001.';
    }
    final prov = int.parse(v.substring(0, 2));
    if (!((prov >= 1 && prov <= 24) || prov == 30)) {
      return 'Código de provincia inválido en el RUC (01 a 24 o 30).';
    }
    final tercer = int.parse(v[2]);
    if (tercer < 6) {
      final errCed = validarCedula(v.substring(0, 10));
      if (errCed != null) {
        return 'RUC de persona natural inválido: $errCed';
      }
    }
    return null;
  }

  /// Pasaporte: 6 a 15 letras o números, en mayúsculas.
  static String? validarPasaporte(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Ingresa el número de pasaporte.';
    if (v != v.toUpperCase()) {
      return 'El pasaporte debe escribirse en letras mayúsculas y números.';
    }
    if (!_pasaporteRegex.hasMatch(v)) {
      return 'El pasaporte debe tener entre 6 y 15 letras mayúsculas o números.';
    }
    return null;
  }

  /// Valida documento según el tipo seleccionado ('CEDULA', 'RUC', 'PASAPORTE').
  static String? validarDocumentoPorTipo(String tipoDocumento, String? valor) {
    switch (tipoDocumento.toUpperCase()) {
      case 'CEDULA':
        return validarCedula(valor);
      case 'RUC':
        return validarRuc(valor);
      case 'PASAPORTE':
        return validarPasaporte(valor);
      default:
        return validarCedula(valor);
    }
  }

  /// Fechas: Entrada desde hoy (Guayaquil) y no más de 365 días adelante; salida posterior; de 1 a 30 noches.
  static String? validarRangoFechas(
    String? fechaInicio,
    String? fechaFin, {
    DateTime? nowUtc,
    int minNoches = 1,
    int maxNoches = 30,
  }) {
    final fIn = (fechaInicio ?? '').trim();
    final fOut = (fechaFin ?? '').trim();
    if (!_isoDateRegex.hasMatch(fIn) || !_isoDateRegex.hasMatch(fOut)) {
      return 'Las fechas deben tener formato YYYY-MM-DD.';
    }
    final hoy = hoyGuayaquil(nowUtc: nowUtc);
    if (fIn.compareTo(hoy) < 0) {
      return 'La fecha de entrada no puede ser anterior a hoy en Guayaquil ($hoy).';
    }
    final diasHastaEntrada = calcularNoches(hoy, fIn);
    if (diasHastaEntrada > 365) {
      return 'La fecha de entrada no puede superar 365 días en el futuro.';
    }
    if (fOut.compareTo(fIn) <= 0) {
      return 'La fecha de salida debe ser posterior a la fecha de entrada.';
    }
    final noches = calcularNoches(fIn, fOut);
    if (noches < minNoches || noches > maxNoches) {
      return 'La estancia debe ser de entre $minNoches y $maxNoches noches.';
    }
    return null;
  }

  /// Huéspedes: Al menos 1 adulto; niños 0 o más; el total no supera capacidadPorHabitacion * cantidadHabitaciones.
  static String? validarHuespedes({
    required int adultos,
    required int ninos,
    required int capacidadPorHabitacion,
    required int cantidadHabitaciones,
  }) {
    if (adultos < 1) {
      return 'Debe haber al menos 1 adulto.';
    }
    if (ninos < 0) {
      return 'La cantidad de niños no puede ser negativa.';
    }
    final maxTotal = capacidadPorHabitacion * cantidadHabitaciones;
    if (adultos + ninos > maxTotal) {
      return 'El total de huéspedes (${adultos + ninos}) supera la capacidad máxima ($maxTotal).';
    }
    return null;
  }

  /// Habitaciones: De 1 a las disponibles.
  static String? validarCantidadHabitaciones(int solicitadas, int disponibles) {
    if (disponibles <= 0) {
      return 'No hay habitaciones disponibles para las fechas seleccionadas.';
    }
    if (solicitadas < 1 || solicitadas > disponibles) {
      return 'Selecciona entre 1 y $disponibles habitación(es) disponibles.';
    }
    return null;
  }
}
