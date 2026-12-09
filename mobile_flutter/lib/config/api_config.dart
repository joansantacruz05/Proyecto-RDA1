class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'https://posada-ec-alojamientos.azurewebsites.net/api/v2',
  );

  static const Duration timeoutLectura = Duration(seconds: 20);
  static const Duration timeoutReserva = Duration(seconds: 45);

  /// Convierte una ruta de imagen relativa del servidor en URL absoluta válida,
  /// o retorna null si no es válida (prohibido usar imágenes de stock inventadas).
  static String? resolveImageUrl(String? rawUrl) {
    if (rawUrl == null) return null;
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      final uri = Uri.tryParse(baseUrl);
      if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
        final origin = '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
        return '$origin$trimmed';
      }
    }
    return null;
  }
}
