import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/features/voice/assistant_screen.dart';

// ConsumerStatefulWidget permite que la pantalla reaccione a los cambios de Riverpod
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // Controladores para capturar lo que el usuario escribe
  final _nombreController = TextEditingController();
  final _edadController = TextEditingController();
  final _preferenciasController = TextEditingController();

  void _guardarPerfil() {
    // 1. Validar que no falten datos importantes
    if (_nombreController.text.isEmpty || _edadController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa tu nombre y edad.')),
      );
      return;
    }

    // 2. Le decimos a Riverpod que guarde los datos en memoria global
    // Usamos ref.read() para llamar a las funciones de nuestro Notifier.
    ref.read(userProvider.notifier).saveUser(
      _nombreController.text,
      int.tryParse(_edadController.text) ?? 18,
      _preferenciasController.text,
    );

    // 3. Mostramos feedback visual de éxito
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('¡Bienvenido, ${_nombreController.text}! Perfil guardado.')),
    );
    
    // 4. Navegamos a la pantalla del Asistente
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const AssistantScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        // Un fondo con gradiente para que se vea muy premium y moderno (Dark/Glass)
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF141E30), Color(0xFF243B55)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.psychology, size: 80, color: Colors.tealAccent),
                  const SizedBox(height: 24),
                  const Text(
                    'Configura tu Asistente',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '¿Cómo quieres que te llame?',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, color: Colors.white70),
                  ),
                  const SizedBox(height: 48),
                  
                  // Cajas de texto (ver método privado abajo)
                  _crearCampoTexto(
                    controller: _nombreController,
                    label: 'Nombre',
                    icon: Icons.person,
                  ),
                  const SizedBox(height: 16),
                  
                  _crearCampoTexto(
                    controller: _edadController,
                    label: 'Edad',
                    icon: Icons.cake,
                    isNumber: true,
                  ),
                  const SizedBox(height: 16),
                  
                  _crearCampoTexto(
                    controller: _preferenciasController,
                    label: 'Preferencias (ej. "Háblame formal")',
                    icon: Icons.settings,
                    maxLines: 2,
                  ),
                  const SizedBox(height: 48),
                  
                  // Botón flotante para guardar
                  ElevatedButton(
                    onPressed: _guardarPerfil,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.tealAccent,
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 8,
                    ),
                    child: const Text(
                      'COMENZAR',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // Pequeña función auxiliar para evitar escribir el mismo código de estilo 3 veces.
  Widget _crearCampoTexto({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isNumber = false,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white60),
        prefixIcon: Icon(icon, color: Colors.tealAccent),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05), // Efecto ligeramente transparente
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.tealAccent, width: 1.5),
        ),
      ),
    );
  }
}
