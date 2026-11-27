import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:aplicacion_sup/core/providers/user_provider.dart';

// ConsumerStatefulWidget permite que la pantalla reaccione a los cambios de Riverpod
class OnboardingScreen extends ConsumerStatefulWidget {
  final bool isEditing;

  const OnboardingScreen({super.key, this.isEditing = false});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  // Controladores para capturar lo que el usuario escribe
  final _nombreController = TextEditingController();
  final _edadController = TextEditingController();
  final _preferenciasController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final current = ref.read(userProvider);
    if (current != null) {
      _nombreController.text = current.nombre;
      _edadController.text = current.edad.toString();
      _preferenciasController.text = current.preferencias;
    }
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _edadController.dispose();
    _preferenciasController.dispose();
    super.dispose();
  }

  Future<void> _guardarPerfil() async {
    // 1. Validar que no falten datos importantes
    if (_nombreController.text.trim().isEmpty || _edadController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, ingresa tu nombre y edad.')),
      );
      return;
    }

    final nombre = _nombreController.text.trim();
    final edad = int.tryParse(_edadController.text.trim()) ?? 18;
    final preferencias = _preferenciasController.text.trim();

    // 2. Guardamos en disco (SharedPreferences) y en memoria global (Riverpod).
    // Si es registro inicial, AsistenteApp cambiará automáticamente a AssistantScreen.
    await ref.read(userProvider.notifier).saveUser(nombre, edad, preferencias);

    if (!mounted) return;

    if (widget.isEditing) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Perfil actualizado para $nombre.')),
      );
      Navigator.of(context).pop();
    }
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
                  if (widget.isEditing)
                    Align(
                      alignment: Alignment.topLeft,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  const Icon(Icons.psychology, size: 80, color: Colors.tealAccent),
                  const SizedBox(height: 24),
                  Text(
                    widget.isEditing ? 'Editar Perfil' : 'Configura tu Asistente',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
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
                    child: Text(
                      widget.isEditing ? 'GUARDAR CAMBIOS' : 'COMENZAR',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
        fillColor: Colors.white.withValues(alpha: 0.05), // Efecto ligeramente transparente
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
