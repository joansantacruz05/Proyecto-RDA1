// Helpers tolerantes para deserialización JSON (Sección 4.1 de la guía oficial).
// Nunca lanzan excepciones por casts directos ni inventan valores falsos.

/// Primer valor no vacío entre [keys], como texto. Ignora mapas y listas.
String? firstString(Map<String, dynamic> json, List<String> keys) {
  for (final k in keys) {
    final v = json[k];
    if (v == null || v is Map || v is List) continue;
    final s = v.toString().trim();
    if (s.isNotEmpty && s.toLowerCase() != 'null') return s;
  }
  return null;
}

/// Número desde 45, 45.5, "45.00", "$1,250.50" o {total|amount|adult|value: ...}.
/// Devuelve null si no se puede interpretar (NUNCA un valor inventado).
double? toDouble(dynamic v) {
  if (v == null || v is bool) return null;
  if (v is num) return v.toDouble();
  if (v is String) {
    final limpio = v.replaceAll(RegExp(r'[^0-9.\-]'), '');
    if (limpio.isEmpty) return null;
    return double.tryParse(limpio);
  }
  if (v is Map) {
    for (final k in const ['total', 'amount', 'adult', 'value', 'precio', 'price']) {
      final r = toDouble(v[k]);
      if (r != null) return r;
    }
  }
  return null;
}

int? toInt(dynamic v) => toDouble(v)?.round();

/// Convierte un importe decimal ("560.00", 560, {"amount": "560.00"}) a centavos enteros
/// para realizar operaciones aritméticas exactas sin errores de punto flotante binario.
int? toCents(dynamic v) {
  final d = toDouble(v);
  if (d == null) return null;
  return (d * 100).round();
}

/// Formatea centavos enteros a texto decimal exacto USD ("$560.00").
String formatUsdFromCents(int? cents) {
  if (cents == null) return 'Precio no disponible';
  final sign = cents < 0 ? '-' : '';
  final absCents = cents.abs();
  final dollars = absCents ~/ 100;
  final rem = (absCents % 100).toString().padLeft(2, '0');
  return '${sign}US\$ $dollars.$rem';
}

/// Formatea un double opcional a texto decimal USD o "Precio no disponible".
String formatUsd(double? amount) {
  if (amount == null) return 'Precio no disponible';
  return formatUsdFromCents((amount * 100).round());
}

/// Extrae una URL de imagen desde string directo, lista de strings o lista de objetos {url}.
String? extractImageUrl(Map<String, dynamic> json) {
  String? foto;
  final fotos = json['photos'] ??
      json['fotos'] ??
      json['imagenes'] ??
      json['imagenesUrls'] ??
      json['images'];

  if (fotos is List && fotos.isNotEmpty) {
    final primera = fotos.first;
    if (primera is Map) {
      foto = firstString(
        Map<String, dynamic>.from(primera),
        const ['url', 'src', 'imagenUrl', 'image_url'],
      );
    } else if (primera != null) {
      final s = primera.toString().trim();
      if (s.isNotEmpty) foto = s;
    }
  } else if (fotos is String && fotos.trim().isNotEmpty) {
    // Algunos campos imagenesUrls vienen separados por coma
    foto = fotos.split(',').first.trim();
  }

  foto ??= firstString(
    json,
    const [
      'imagenUrl',
      'imagen_url',
      'foto_url',
      'image_url',
      'imagen',
      'image',
      'thumbnail',
    ],
  );
  return (foto != null && foto.isNotEmpty) ? foto : null;
}

/// Lista de elementos desde `[...]`, `{data: [...]}`, `{items: [...]}`, `{orders: [...]}` o `{opciones: [...]}`.
List<Map<String, dynamic>> extraerLista(dynamic decoded) {
  dynamic lista = decoded;
  if (decoded is Map) {
    lista = decoded['data'] ??
        decoded['items'] ??
        decoded['results'] ??
        decoded['content'] ??
        decoded['orders'] ??
        decoded['reservas'] ??
        decoded['opciones'] ??
        decoded['habitaciones'];
  }
  if (lista is! List) return const [];
  return lista.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList();
}
