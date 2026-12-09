import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/app_state_provider.dart';
import 'screens/catalogo_screen.dart';
import 'utils/luxe_ui.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppStateProvider()..cargarSesionGuardada(),
      child: const LuxeStaysApp(),
    ),
  );
}

class LuxeStaysApp extends StatelessWidget {
  const LuxeStaysApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LuxeStays Alojamientos',
      debugShowCheckedModeBanner: false,
      theme: LuxeUI.theme,
      home: const CatalogoScreen(),
    );
  }
}
