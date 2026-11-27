import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/features/onboarding/onboarding_screen.dart';
import 'package:aplicacion_sup/features/voice/assistant_screen.dart';

void main() async {
  // Asegura que los conectores de Flutter con el motor nativo estén listos
  WidgetsFlutterBinding.ensureInitialized();

  // Cargamos variables de entorno locales si existen
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("No se encontró el archivo .env, asegúrate de crearlo.");
  }

  // Inicializamos almacenamiento local antes de arrancar la interfaz
  final prefs = await SharedPreferences.getInstance();

  // ProviderScope guarda la memoria global e inyecta SharedPreferences
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const AsistenteApp(),
    ),
  );
}

class AsistenteApp extends ConsumerWidget {
  const AsistenteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userProfile = ref.watch(userProvider);

    return MaterialApp(
      title: 'LIS - Asistente Personal',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      // Si ya existe perfil guardado, entra directo al asistente; si no, pide registro
      home: userProfile == null ? const OnboardingScreen() : const AssistantScreen(),
    );
  }
}
