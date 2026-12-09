import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/app_state_provider.dart';
import '../services/api_service.dart';
import '../utils/luxe_ui.dart';
import '../utils/validators.dart';

class AccesoScreen extends StatefulWidget {
  const AccesoScreen({super.key});

  @override
  State<AccesoScreen> createState() => _AccesoScreenState();
}

class _AccesoScreenState extends State<AccesoScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _esRegistro = false;
  bool _enviando = false;
  String? _error;

  final _nombreCtrl = TextEditingController();
  final _correoCtrl = TextEditingController();
  final _contrasenaCtrl = TextEditingController();
  final _cedulaCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _correoCtrl.dispose();
    _contrasenaCtrl.dispose();
    _cedulaCtrl.dispose();
    _telefonoCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando) return;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _enviando = true);
    final state = context.read<AppStateProvider>();

    try {
      if (_esRegistro) {
        await state.registrarYEntrar(
          nombre: _nombreCtrl.text.trim(),
          correo: _correoCtrl.text.trim().toLowerCase(),
          contrasena: _contrasenaCtrl.text,
          telefono: _telefonoCtrl.text.trim(),
          identificacion: _cedulaCtrl.text.trim(),
        );
      } else {
        await state.iniciarSesion(
          correo: _correoCtrl.text.trim().toLowerCase(),
          contrasena: _contrasenaCtrl.text,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.detail);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo conectar con el servidor. Reintenta.');
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_esRegistro ? 'Crear Cuenta LuxeStays' : 'Iniciar Sesión'),
      ),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: LuxeUI.navy,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const Icon(Icons.diamond_outlined, color: LuxeUI.gold, size: 34),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      _esRegistro
                          ? 'Registra tus datos una sola vez: se autocompletarán en todas tus reservas.'
                          : 'Accede a tu cuenta para autocompletar tus datos y gestionar tus reservas.',
                      style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_esRegistro) ...[
              TextFormField(
                controller: _nombreCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: LuxeValidators.validarNombreCompleto,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _cedulaCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Cédula ecuatoriana (10 dígitos numéricos)',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: LuxeValidators.validarCedula,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _correoCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Correo electrónico (en minúsculas)',
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: LuxeValidators.validarCorreo,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contrasenaCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Contraseña',
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Ingresa tu contraseña.';
                if (_esRegistro && v.length < 8) {
                  return 'La contraseña debe tener entre 8 y 16 caracteres, mayúscula, número y símbolo.';
                }
                return null;
              },
            ),
            if (_esRegistro) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _telefonoCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Teléfono móvil (10 dígitos numéricos, ej: 099...)',
                  prefixIcon: Icon(Icons.phone_android_outlined),
                ),
                validator: LuxeValidators.validarTelefono,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: LuxeUI.crimson, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _enviando ? null : _enviar,
              icon: Icon(_esRegistro ? Icons.person_add_alt_1 : Icons.login),
              label: Text(
                _enviando
                    ? 'Autenticando...'
                    : (_esRegistro ? 'Registrarse y Continuar' : 'Ingresar'),
              ),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: _enviando
                  ? null
                  : () => setState(() {
                        _esRegistro = !_esRegistro;
                        _error = null;
                      }),
              child: Text(
                _esRegistro
                    ? '¿Ya tienes cuenta? Inicia sesión'
                    : '¿No tienes cuenta? Regístrate aquí',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
