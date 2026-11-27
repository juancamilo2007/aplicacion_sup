import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Proveedor de SharedPreferences inyectado desde main()
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider debe inicializarse en main()');
});

// 1. MODELO DE DATOS
// Define qué información compone el perfil de nuestro usuario.
class UserProfile {
  final String nombre;
  final int edad;
  final String preferencias;

  UserProfile({
    required this.nombre,
    required this.edad,
    required this.preferencias,
  });

  UserProfile copyWith({
    String? nombre,
    int? edad,
    String? preferencias,
  }) {
    return UserProfile(
      nombre: nombre ?? this.nombre,
      edad: edad ?? this.edad,
      preferencias: preferencias ?? this.preferencias,
    );
  }
}

// 2. EL NOTIFICADOR DE ESTADO (CEREBRO LOCAL CON PERSISTENCIA)
class UserNotifier extends Notifier<UserProfile?> {
  static const _keyNombre = 'user_nombre';
  static const _keyEdad = 'user_edad';
  static const _keyPreferencias = 'user_preferencias';

  @override
  UserProfile? build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final nombre = prefs.getString(_keyNombre);
    if (nombre == null || nombre.trim().isEmpty) {
      return null;
    }
    return UserProfile(
      nombre: nombre,
      edad: prefs.getInt(_keyEdad) ?? 18,
      preferencias: prefs.getString(_keyPreferencias) ?? '',
    );
  }

  // Guarda el perfil tanto en disco (SharedPreferences) como en memoria global (Riverpod).
  Future<void> saveUser(String nombre, int edad, String preferencias) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final nombreLimpio = nombre.trim();
    final preferenciasLimpias = preferencias.trim();

    await prefs.setString(_keyNombre, nombreLimpio);
    await prefs.setInt(_keyEdad, edad);
    await prefs.setString(_keyPreferencias, preferenciasLimpias);

    state = UserProfile(
      nombre: nombreLimpio,
      edad: edad,
      preferencias: preferenciasLimpias,
    );
  }

  // Permite borrar el perfil local si el usuario desea reiniciar el registro.
  Future<void> clearUser() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.remove(_keyNombre);
    await prefs.remove(_keyEdad);
    await prefs.remove(_keyPreferencias);
    state = null;
  }
}

// 3. EL PROVEEDOR GLOBAL
final userProvider = NotifierProvider<UserNotifier, UserProfile?>(() {
  return UserNotifier();
});
