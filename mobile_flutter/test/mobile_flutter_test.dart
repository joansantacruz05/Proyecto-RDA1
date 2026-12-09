import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:mobile_flutter/models/json_utils.dart';
import 'package:mobile_flutter/models/servicio_item.dart';
import 'package:mobile_flutter/providers/app_state_provider.dart';
import 'package:mobile_flutter/screens/catalogo_screen.dart';
import 'package:mobile_flutter/services/api_service.dart';
import 'package:mobile_flutter/utils/validators.dart';

void main() {
  group('1. Validaciones (lib/utils/validators.dart)', () {
    test('Cédula ecuatoriana válida (Módulo 10) e inválidas', () {
      expect(LuxeValidators.validarCedula('1600222176'), isNull);
      expect(LuxeValidators.validarCedula('1710034065'), isNull);
      // Dígito verificador incorrecto
      expect(LuxeValidators.validarCedula('1600222179'), isNotNull);
      // Provincia inválida (99)
      expect(LuxeValidators.validarCedula('9900222176'), isNotNull);
      // Tercer dígito >= 6
      expect(LuxeValidators.validarCedula('1760034065'), isNotNull);
      // Prohibido Consumidor Final
      expect(LuxeValidators.validarCedula('9999999999'), isNotNull);
    });

    test('RUC ecuatoriano válido (13 dígitos termina en 001) e inválidos', () {
      expect(LuxeValidators.validarRuc('1600222176001'), isNull);
      expect(LuxeValidators.validarRuc('1600222176002'), isNotNull);
      expect(LuxeValidators.validarRuc('9999999999999'), isNotNull);
    });

    test('Pasaporte válido (6-15 alfanuméricos en mayúsculas) e inválidos', () {
      expect(LuxeValidators.validarPasaporte('AB123456'), isNull);
      expect(LuxeValidators.validarPasaporte('ab123456'), isNotNull);
      expect(LuxeValidators.validarPasaporte('A12'), isNotNull);
    });

    test('Teléfono móvil de Ecuador e internacional', () {
      expect(LuxeValidators.validarTelefono('0991234567'), isNull);
      expect(LuxeValidators.validarTelefono('+593991234567'), isNull);
      expect(LuxeValidators.validarTelefono('+13051234567'), isNull);
      expect(LuxeValidators.validarTelefono('0812345'), isNotNull);
    });

    test('Correo electrónico en minúsculas y nombre completo con tildes/ñ', () {
      expect(LuxeValidators.validarCorreo('cliente@luxestays.ec'), isNull);
      expect(LuxeValidators.validarCorreo('Cliente@luxestays.ec'), isNotNull);
      expect(LuxeValidators.validarNombreCompleto("Sebastián Núñez O'Connor"), isNull);
      expect(LuxeValidators.validarNombreCompleto('A1'), isNotNull);
    });

    test('Fechas en los bordes (America/Guayaquil UTC-5) y cálculo de noches', () {
      final refUtc = DateTime.utc(2026, 11, 20, 3, 0, 0); // En GYE (UTC-5) aún es 2026-11-19 22:00
      expect(LuxeValidators.hoyGuayaquil(nowUtc: refUtc), equals('2026-11-19'));
      expect(LuxeValidators.calcularNoches('2026-11-19', '2026-11-23'), equals(4));

      // Mismo día de hoy en Guayaquil y 1 noche -> Válido
      expect(
        LuxeValidators.validarRangoFechas('2026-11-19', '2026-11-20', nowUtc: refUtc),
        isNull,
      );
      // Fecha pasada (ayer en Guayaquil) -> Inválido
      expect(
        LuxeValidators.validarRangoFechas('2026-11-18', '2026-11-20', nowUtc: refUtc),
        isNotNull,
      );
      // Más de 30 noches -> Inválido
      expect(
        LuxeValidators.validarRangoFechas('2026-11-19', '2026-12-25', nowUtc: refUtc),
        isNotNull,
      );
    });
  });

  group('2. Deserialización Polimórfica Tolerante (fromJson)', () {
    test('Precio como 45, "45.00" o {"total": 45} y conversión a centavos', () {
      expect(toDouble(45), equals(45.0));
      expect(toDouble('45.00'), equals(45.0));
      expect(toDouble({'total': 45}), equals(45.0));
      expect(toCents('560.00'), equals(56000));
      expect(formatUsdFromCents(56000), equals('US\$ 560.00'));
      expect(formatUsd(null), equals('Precio no disponible'));
    });

    test('Foto como texto, lista de textos o lista de objetos {url}', () {
      final s1 = ServicioItem.fromJson({
        'id': 'ALO-1',
        'nombre': 'Hotel 1',
        'imagenUrl': 'https://cdn.example.com/h1.jpg',
        'precioPorNoche': 50,
      });
      expect(s1.imagenUrl, equals('https://cdn.example.com/h1.jpg'));
      expect(s1.precio, equals(50.0));

      final s2 = ServicioItem.fromJson({
        '_id': 'ALO-2',
        'name': 'Hotel 2',
        'photos': ['https://cdn.example.com/h2.jpg'],
        'price': '85.50',
      });
      expect(s2.id, equals('ALO-2'));
      expect(s2.imagenUrl, equals('https://cdn.example.com/h2.jpg'));
      expect(s2.precio, equals(85.50));

      final s3 = ServicioItem.fromJson({
        'alojamiento_id': 'ALO-3',
        'titulo': 'Hotel 3',
        'imagenes': [
          {'url': 'https://cdn.example.com/h3.jpg'}
        ],
        'precio': {'total': 120},
      });
      expect(s3.id, equals('ALO-3'));
      expect(s3.imagenUrl, equals('https://cdn.example.com/h3.jpg'));
      expect(s3.precio, equals(120.0));
    });

    test('Respuesta como [...] o {data: [...]}', () {
      final listDirect = extraerLista([
        {'id': 'ALO-757'}
      ]);
      final listWrapped = extraerLista({
        'data': [
          {'id': 'ALO-757'}
        ],
        'metadata': {'total_results': 1}
      });
      expect(listDirect.length, equals(1));
      expect(listWrapped.length, equals(1));
      expect(listWrapped.first['id'], equals('ALO-757'));
    });
  });

  group('3. Reutilización de Idempotency-Key en reintentos', () {
    test('Dos llamadas con la misma Idempotency-Key envían exactamente el mismo header UUID', () async {
      final receivedKeys = <String>[];
      int attempt = 0;

      ApiService.httpClient = MockClient((request) async {
        attempt++;
        receivedKeys.add(request.headers['Idempotency-Key'] ?? '');
        if (attempt == 1) {
          return http.Response(
            jsonEncode({
              'title': 'Gateway Timeout',
              'status': 504,
              'code': 'GATEWAY_TIMEOUT',
              'detail': 'Timeout temporal simulado',
            }),
            504,
          );
        }
        return http.Response(
          jsonEncode({
            'orderId': 'c1a2b3c4-d5e6-7890-1234-567890abcdef',
            'externalOrderId': 'ORD-HTL-7788',
            'codigoReserva': 'BK-HOTEL-7788',
            'estado': 'CONFIRMED',
            'alojamientoId': 'ALO-757',
            'alojamientoNombre': 'Posada Ecuatoriana / LuxeStay',
            'tipoHabitacionCodigo': 'SUITE_DELUXE',
            'checkinFecha': '2026-12-01',
            'checkoutFecha': '2026-12-03',
            'noches': 2,
            'total': '100.00',
          }),
          201,
        );
      });

      const fixedKey = '550e8400-e29b-41d4-a716-446655440000';
      final payload = {'alojamientoId': 'ALO-757'};

      await expectLater(
        () => ApiService.crearReserva(payload, idempotencyKey: fixedKey, token: 'jwt-test'),
        throwsA(isA<ApiException>()),
      );

      final reserva = await ApiService.crearReserva(
        payload,
        idempotencyKey: fixedKey,
        token: 'jwt-test',
      );

      expect(receivedKeys, equals([fixedKey, fixedKey]));
      expect(reserva.codigoReserva, equals('BK-HOTEL-7788'));
    });
  });

  group('4. Estados Vacío y de Error del Catálogo (Sin Mocks Falsos)', () {
    testWidgets('Muestra "No hay servicios disponibles" y botón Reintentar cuando la API devuelve []', (tester) async {
      ApiService.httpClient = MockClient((_) async {
        return http.Response(jsonEncode({'data': [], 'metadata': {'total_results': 0}}), 200);
      });

      final provider = AppStateProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(home: CatalogoScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No hay servicios disponibles'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('Muestra mensaje de error del servidor y botón Reintentar cuando la API falla', (tester) async {
      ApiService.httpClient = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'title': 'Service Unavailable',
            'status': 503,
            'code': 'PROVIDER_DISABLED',
            'detail': 'Nodo en mantenimiento programado',
          }),
          503,
        );
      });

      final provider = AppStateProvider();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: const MaterialApp(home: CatalogoScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Nodo en mantenimiento programado'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
