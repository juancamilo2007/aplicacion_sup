import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  // Un método útil para duplicar el perfil cambiando solo algunos datos si hace falta.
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

// 2. EL NOTIFICADOR DE ESTADO (CEREBRO LOCAL) VERSIÓN MODERNA
// Administra el perfil de usuario en la memoria de la aplicación.
class UserNotifier extends Notifier<UserProfile?> {
  
  @override
  UserProfile? build() {
    // Retornamos "null" como estado inicial (asumiendo que aún no hay usuario registrado).
    return null;
  }

  // Este método será llamado por la pantalla de registro cuando el usuario presione "Guardar".
  void saveUser(String nombre, int edad, String preferencias) {
    // Al asignarle un nuevo valor a "state", toda la app se actualiza automáticamente.
    state = UserProfile(nombre: nombre, edad: edad, preferencias: preferencias);
    
    // TODO: Más adelante agregaremos aquí la lógica para guardar en MongoDB y Caché Local.
  }
}

// 3. EL PROVEEDOR GLOBAL (MODERNO)
// Usamos NotifierProvider en lugar de StateNotifierProvider
final userProvider = NotifierProvider<UserNotifier, UserProfile?>(() {
  return UserNotifier();
});
