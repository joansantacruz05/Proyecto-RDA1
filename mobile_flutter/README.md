# LuxeStays Mobile (Flutter · RDA3)

Cliente móvil en **Flutter (Dart)** para el servicio de **Alojamientos (`LuxeStays / Posada Ecuatoriana — ALO-757`)**. Consume exclusivamente la API REST ya desplegada en Azure (`https://posada-ec-alojamientos.azurewebsites.net/api/v2`) sin modificar ningún archivo del backend ni sus contratos OpenAPI v2.2.0.

---

## 1. Fase 0 — Descubrimiento del Contrato Real del Backend (Solo Lectura)

Antes de programar, se inspeccionaron en modo lectura `backend/src/modules/alojamientos/alojamientos.controller.ts`, `backend/src/modules/reservas/reservas.controller.ts`, `backend/src/modules/auth/auth.controller.ts`, los DTO en `backend/src/modules/reservas/dto/` y `alojamientos-openapi-v2.yaml`.

> **Nota sobre el prefijo de versión:** En `backend/src/main.ts`, el middleware dual reescribe toda petición entrante a `/api/v2/*` hacia `/api/v1/*`, manteniendo compatibilidad 1:1 en todas las rutas listadas a continuación.

| Función en la app | Método + Ruta real verificada en el backend | Cuerpo / Query Params | Forma de la respuesta real confirmada |
| :--- | :--- | :--- | :--- |
| **Listar catálogo** | `GET /alojamientos?page=1&limit=20` | Query opcionales: `page`, `limit`, `ciudad`, `estrellas`, `minPrecio`, `maxPrecio` | `{ data: [ { id, nombre, descripcion, imagenUrl, estado, destino, direccion, horaCheckIn, horaCheckOut, estrellas, precioPorNoche, moneda, habitacionesDisponibles, estaReservado, tienePiscina } ], metadata: { total_results, page, limit, total_pages, has_next } }` |
| **Detalle** | `GET /alojamientos/{id}` | Path param `{id}` (ej. `ALO-757`) | Objeto con `{ id, nombre, descripcion, imagenUrl, destino, direccion, horaCheckIn, horaCheckOut, politicaCancelacion, estaReservado, numHabitaciones, numCamas, tipoCamas, habitaciones: [...] }` |
| **Habitaciones** | `GET /alojamientos/{id}/habitaciones` | Path param `{id}` | Lista `[ { id, alojamientoId, nombre, tipoHabitacionCodigo, codigo, capacidadAdultos, capacidadNinos, precioPorNoche, cantidadDisponible, habitacionesRemanentes, disponible, imagenesUrls, tipoCamas, estado } ]` |
| **Disponibilidad por fechas** | `GET /alojamientos/{id}/availability?checkin=YYYY-MM-DD&checkout=YYYY-MM-DD&adults=N&rooms=M` | Query: `checkin`, `checkout`, `adults`, `rooms`, opcional `tipoHabitacionCodigo` | `{ alojamientoId, checkin, checkout, noches, disponible, estaDisponible, habitacionesRemanentes, opciones: [ { tipoHabitacionCodigo, codigo, nombre, disponible, estaDisponible, habitacionesRemanentes, capacidadAdultos, capacidadNinos, capacidadMax, precioNoche, precioTotalEstancia, regimen, planTarifaCodigo } ] }` |
| **Cotización** | `POST /alojamientos/availability` | Body JSON: `{ alojamientoId, tipoHabitacionCodigo, fechaInicio, fechaFin, cantidadHabitaciones, planTarifaCodigo }` | `{ alojamientoId, tipoHabitacionCodigo, estaDisponible, habitacionesRemanentes, nochesEstancia, precioTotalCotizado, cotizacionId, tarifaValidaHasta, currency: "USD", planTarifaCodigo, desglosePrecio: { subtotal, iva, tasaMunicipal, total, moneda: "USD" } }` |
| **Crear reserva** | `POST /alojamientos/orders/create` | Header obligatorio: `Idempotency-Key` (UUID v4) + `Authorization: Bearer <JWT>`. Body (`CreateOrderDto`): `{ alojamientoId, tipoHabitacionCodigo, fechaInicio, fechaFin, cantidadHabitaciones, ocupantes: { adultos, ninos }, cotizacionId, totalPagar, currency: "USD", canalOrigen: "WEB_DIRECT", payment_method, huespedTitular: { nombreCompleto, tipoDocumento, identificacion, email, telefono, nacionalidad } }` | `HTTP 201`: `{ orderId, id, reservaId, externalOrderId, codigoReserva, estado: "CONFIRMED", alojamientoId, alojamientoNombre, tipoHabitacionCodigo, tipoHabitacion, cantidadHabitaciones, checkinFecha, checkoutFecha, noches, horaCheckIn, horaCheckOut, huespedTitular, desgloseFiscal: { subtotal, iva, tasaMunicipal, total, moneda }, total }` |
| **Mis reservas** | `GET /reservas/mias` | Header: `Authorization: Bearer <JWT>` | Lista `[ { id, ordenId, fechaEntrada, fechaSalida, precioTotal, subtotal, iva, tasaMunicipal, numeroPersonas, checkinRealizado, checkoutRealizado, estadoId, estadoNombre, habitacionNombre, alojamientoId, alojamientoNombre, imagenUrl, alojamientoDestino, horaCheckIn, horaCheckOut } ]` |
| **Cancelar** | `POST /alojamientos/orders/{id}/cancel` (y alias `POST /reservas/{id}/cancel`) | Header obligatorio: `Idempotency-Key` (UUID v4) + `Authorization: Bearer <JWT>`. Body (`CancelOrderDto`): `{ motivo, solicitadoPor: "CLIENTE" }` | `HTTP 200`: `{ orderId, external_order_id, estado: "CANCELLED", refundStatus, codigoReembolso, porcentajeReembolso, montoReembolsado, montoPenalidad, penalidad, cuposRestaurados, yaCancelada, timestamp }` |
| **Iniciar sesión y registrarse** | `POST /auth/login`<br>`POST /auth/register` | Login (`LoginDto`): `{ correo, contrasena }`<br>Register (`CrearUsuarioDto`): `{ nombre, correo, contrasena, telefono, edad }` | Login `HTTP 200`: `{ access_token, usuario: { id, nombre, correo, rol, scopes } }`<br>Register `HTTP 201`: `{ id, nombre, correo, rol }` |

---

## 2. Cómo Ejecutar, Probar y Compilar el APK

> **En Windows PowerShell:** ejecutar un comando por línea (sin `&&`).

```powershell
cd mobile_flutter

flutter pub get

flutter analyze

flutter test

flutter run --dart-define=API_URL=https://posada-ec-alojamientos.azurewebsites.net/api/v2

flutter build apk --release --dart-define=API_URL=https://posada-ec-alojamientos.azurewebsites.net/api/v2
```

El APK de release se genera en:
`mobile_flutter/build/app/outputs/flutter-apk/app-release.apk`
