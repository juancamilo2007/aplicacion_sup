import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Importaremos nuestra pantalla de Onboarding más adelante
import 'package:aplicacion_sup/features/onboarding/onboarding_screen.dart';

void main() async {
  // Asegura que los conectores de Flutter con el motor nativo estén listos
  // (necesario antes de cargar archivos como el .env)
  WidgetsFlutterBinding.ensureInitialized();

  // Cargamos nuestras variables secretas (crearemos el archivo .env en el siguiente paso)
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("No se encontró el archivo .env, asegúrate de crearlo.");
  }

  // ProviderScope es el "cerebro" de Riverpod que guarda la memoria global
  runApp(const ProviderScope(child: AsistenteApp()));
}

class AsistenteApp extends StatelessWidget {
  const AsistenteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Asistente Personal',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple, // Un color moderno por defecto
          brightness: Brightness.dark,  // Tema oscuro para que luzca premium
        ),
        useMaterial3: true,
      ),
      // Lanzamos nuestra pantalla gráfica principal
      home: const OnboardingScreen(),
    );
  }
}
