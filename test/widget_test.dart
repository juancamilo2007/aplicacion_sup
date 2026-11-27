import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:aplicacion_sup/core/providers/user_provider.dart';
import 'package:aplicacion_sup/main.dart';

void main() {
  testWidgets('AsistenteApp shows OnboardingScreen when no profile is saved', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const AsistenteApp(),
      ),
    );

    expect(find.text('Configura tu Asistente'), findsOneWidget);
    expect(find.text('COMENZAR'), findsOneWidget);
  });

  testWidgets('AsistenteApp skips OnboardingScreen when profile exists in prefs', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'user_nombre': 'Carlos',
      'user_edad': 25,
      'user_preferencias': 'Directo',
    });
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const AsistenteApp(),
      ),
    );

    expect(find.text('¡Hola, Carlos!'), findsOneWidget);
    expect(find.text('Lis en línea'), findsOneWidget);
  });
}
