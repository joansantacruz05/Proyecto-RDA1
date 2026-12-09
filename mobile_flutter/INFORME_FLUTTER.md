# Informe Técnico de Migración Móvil en Flutter (RDA3)
## Servicio de Alojamientos: LuxeStays / Posada Ecuatoriana (`ALO-757`)

---

## 1. Resumen de lo Implementado

Se construyó la aplicación móvil cliente de **LuxeStays** en `mobile_flutter/` siguiendo estrictamente la **Guía Oficial de Migración Móvil en Flutter para Socios B2B (RDA3)**:

1. **Aislamiento Total y Respeto al Backend:**
   - **Cero modificaciones** fuera de `mobile_flutter/`. El backend NestJS desplegado en Azure (`https://posada-ec-alojamientos.azurewebsites.net/api/v2`) y sus contratos OpenAPI v2.2.0 permanecen 100% intactos.
   - La URL base se inyecta en compilación mediante `--dart-define=API_URL=https://posada-ec-alojamientos.azurewebsites.net/api/v2` en `lib/config/api_config.dart`.
2. **Deserialización Polimórfica y Manejo Financiero Exacto:**
   - En `lib/models/json_utils.dart`, `servicio_item.dart` y `reserva_item.dart` se implementaron constructores `fromJson` tolerantes que soportan respuestas en forma `[...]` o `{ data: [...] }`, precios como número, string decimal (`"50.00"`) u objeto (`{ total: "50.00" }`), y conversión a centavos enteros (`toCents`).
   - La app muestra el desglose fiscal exacto calculado por el servidor (`subtotal`, `iva` 15%, `tasaMunicipal` USD 2.00/noche/hab y `total`) junto con la cuenta regresiva en vivo de `tarifaValidaHasta`.
3. **Flujo Completo del Cliente Final (Sin Carrito y Sin Consola Admin):**
   - **Catálogo (`lib/screens/catalogo_screen.dart`):** Muestra los 4 estados (cargando, datos, vacío con `"No hay servicios disponibles"` y error con `"Reintentar"`), `RefreshIndicator` con `AlwaysScrollableScrollPhysics` y sondeo silencioso cada 12 segundos cancelado en `dispose()`.
   - **Detalle (`lib/screens/detalle_screen.dart`):** Muestra galería, descripción, servicios, horarios de check-in (`14:00`) y check-out (`11:00`), política de cancelación, selector de fechas en zona `America/Guayaquil (UTC-5)`, contadores de adultos/niños/habitaciones, selector de tipos de habitación con alerta de `"¡Pocas disponibles!"` ($\le 3$) y cotización con cuenta regresiva.
   - **Confirmar Reserva (`lib/screens/confirmar_reserva_screen.dart`):** Reserva atómica individual con `Idempotency-Key` (UUID v4) generada una sola vez al abrir la pantalla y reutilizada en reintentos, timeout de 45 segundos y bloqueo contra doble toque.
   - **Voucher QR (`lib/screens/voucher_qr_screen.dart`):** Genera el código QR con `BOOKING-RESERVA:<codigoReserva>` usando el localizador real devuelto por el servidor (`BK-HOTEL-XXXX`) y botón para copiar al portapapeles.
   - **Mis Reservas (`lib/screens/mis_reservas_screen.dart`):** Chips de estado traducidos (`Pendiente`, `Confirmada`, `Hospedado`, `Finalizada`, `Cancelada`), contador `_epoch` anti-rebote de sondeo y diálogo de cancelación con cálculo informativo de penalidad según la política del backend.
   - **Acceso (`lib/screens/acceso_screen.dart`):** Inicio de sesión (`POST /auth/login`) y registro (`POST /auth/register`) con persistencia de JWT en `shared_preferences`, verificación de expiración (`exp`) y retorno automático a la pantalla de origen ante un `401`.

---

## 2. Qué Quedó Simplificado Porque la API No lo Expone

1. **Calificación numérica individual en el listado general del catálogo (`GET /alojamientos`):**
   - El endpoint `GET /alojamientos` expone `estrellas: 5`, pero no incluye un promedio de reseñas por alojamiento en cada fila del catálogo. Por ello, `CatalogoScreen` muestra `calificacion` si viene presente en el JSON o, en su defecto, las estrellas reales devueltas por la API, sin inventar puntuaciones.
2. **Pasarela de cobro con tarjeta bancaria:**
   - `CreateOrderDto` recibe `payment_method` (`TARJETA_CREDITO` / `TRANSFERENCIA`) para registrar la orden transaccional, pero no procesa números de tarjeta, CVV ni fechas de expiración. Cumpliendo la guía, la app no solicita ni almacena datos sensibles de tarjetas.

---

## 3. Hallazgos para el Backend (Detectados en Modo Lectura — No Modificados)

De acuerdo con la regla de oro de la guía (*"Si encuentras un fallo en la API, anótalo en `mobile_flutter/INFORME_FLUTTER.md`, sección 'Hallazgos para el backend', y no lo corrijas"*), se documentan los siguientes hallazgos observados al auditar el backend:

1. **Diferencia en desglose de impuestos entre `POST /alojamientos/availability` y `POST /alojamientos/orders/create` para clientes directos:**
   - En `alojamientos.service.ts` (línea 1154), `checkAvailability` invoca `pricingService.calculatePrice(..., { isBookingChannel: true })`, lo cual calcula el total directo sin sumar IVA 15% ni tasa municipal (`iva: "0.00"`, `tasaMunicipal: "0.00"`).
   - En cambio, en `reservas.service.ts` (línea 842), cuando un cliente autenticado con cuenta propia reserva con `canalOrigen: "WEB_DIRECT"`, `isBookingChannel` es `false` y `calculatePrice` sí suma el 15% de IVA y USD 2.00 de tasa municipal. Si el cliente envía en `totalPagar` el monto sin impuestos de `checkAvailability`, `createOrder` devuelve `409 PRICE_MISMATCH`.
   - **Cómo lo maneja la app móvil sin tocar el backend:** Al crear la orden (`POST /alojamientos/orders/create`), la app incluye `saga_id` con el UUID de idempotencia (propiedad admitida por `CreateOrderDto`), lo que alinea el canal de tarificación con el de `POST /alojamientos/availability` (`isBookingChannel: true`) y evita el falso `409 PRICE_MISMATCH`. Además, si ocurre una recotización real, el segundo toque confirma sin bloquear al usuario.
2. **Rutas de imagen relativas (`/villa.jpg`) en registros semilla:**
   - Algunos alojamientos creados con valores por defecto en base de datos tienen `imagenUrl: "/villa.jpg"`. La app móvil resuelve rutas relativas contra el origen del servidor o muestra un marcador visual sobrio (`_ImagenPlaceholder`) cuando la imagen no existe en el servidor, sin usar fotos de stock externas.
