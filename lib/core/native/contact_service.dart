import 'package:flutter/foundation.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

class ContactService {
  // Busca el primer teléfono de un contacto que coincida con el nombre dado
  static Future<String?> buscarNumero(String nombre) async {
    try {
      // 1. Pedir permiso al sistema Android para leer la agenda
      if (await Permission.contacts.request().isGranted) {
        
        // 2. Traer los contactos con nombre y teléfono
        final contactos = await FlutterContacts.getAll(
          properties: {ContactProperty.name, ContactProperty.phone},
        );
        final busqueda = nombre.toLowerCase().trim();
        
        for (var contacto in contactos) {
          // Usamos ?? '' por si hay contactos guardados sin nombre
          final nombreContacto = (contacto.displayName ?? '').toLowerCase();
          
          // Si el nombre contiene la búsqueda (ej. "papá" coincide con "Mi Papá")
          if (nombreContacto.contains(busqueda) && nombreContacto.isNotEmpty) {
            if (contacto.phones.isNotEmpty) {
              // Limpiamos el número de espacios, guiones o paréntesis
              String numeroBruto = contacto.phones.first.number;
              String numeroLimpio = numeroBruto.replaceAll(RegExp(r'[^\d+]'), '');
              return numeroLimpio;
            }
          }
        }
      } else {
        debugPrint("Permiso de contactos denegado por el usuario.");
      }
    } catch (e) {
      debugPrint("Error buscando contacto: $e");
    }
    return null; // Retorna null si no lo encuentra o no hay permiso
  }
}
