import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/utils/validators.dart';
import 'package:unimet_app/views/auth/widgets/password_field.dart';

/// Problema A: al escribir de más, pulsar el ojo y borrar por debajo de 8, el
/// campo se bloquea. El error "Mínimo 8 caracteres" aparece en pleno tecleo
/// (Form con AutovalidateMode.onUserInteraction) y cambia la altura del campo.
void main() {
  Future<Map<String, double>> bombearYMedir(
    WidgetTester tester,
    TextEditingController c,
    FocusNode n,
    String texto,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            // Igual que AuthCard (auth_card.dart): el error sale en cada tecla.
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              children: [
                PasswordField(
                  controller: c,
                  label: 'Contraseña',
                  focusNode: n,
                  validator: Validators.password,
                ),
                const Text('DEBAJO'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextFormField), texto);
    await tester.pumpAndSettle();
    return {
      'textfield': tester.getSize(find.byType(TextField)).height,
      'decorator': tester.getSize(find.byType(InputDecorator)).height,
      'yDebajo': tester.getTopLeft(find.text('DEBAJO')).dy,
    };
  }

  testWidgets('La altura del campo NO cambia al cruzar los 8 caracteres',
      (tester) async {
    final c = TextEditingController();
    final n = FocusNode();
    addTearDown(c.dispose);
    addTearDown(n.dispose);

    final valido = await bombearYMedir(tester, c, n, '123456789'); // 9
    expect(find.text('Mínimo 8 caracteres'), findsNothing);

    final error = await bombearYMedir(tester, c, n, '1234567'); // 7
    expect(find.text('Mínimo 8 caracteres'), findsOneWidget);

    // ignore: avoid_print
    print('[bloqueo] con 9 chars=$valido');
    // ignore: avoid_print
    print('[bloqueo] con 7 chars=$error');

    expect(
      error['decorator'],
      valido['decorator'],
      reason: 'El error no debe cambiar la altura del campo en pleno tecleo.',
    );
  });

  testWidgets('20 veces: escribir 9, ojo y borrar hasta 0 (cruzando los 8)',
      (tester) async {
    final c = TextEditingController();
    final n = FocusNode();
    addTearDown(c.dispose);
    addTearDown(n.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Form(
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: PasswordField(
              controller: c,
              label: 'Contraseña',
              focusNode: n,
              validator: Validators.password,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextFormField));
    await tester.pump();

    for (var i = 0; i < 20; i++) {
      await tester.enterText(find.byType(TextFormField), 'Aa1aaaaaaa'); // 9
      await tester.pump();

      await tester.tap(find.byType(IconButton)); // ojo
      await tester.pump(const Duration(milliseconds: 80));

      // Borrar hasta 0, cruzando los 8.
      for (var k = 0; k < 9; k++) {
        await tester.enterText(
          find.byType(TextFormField),
          'Aa1aaaaaaa'.substring(0, 8 - k),
        );
        await tester.pump();
      }

      expect(c.text, isEmpty, reason: 'Ronda $i: el borrado no llegó a 0.');
      expect(n.hasFocus, isTrue, reason: 'Ronda $i: se perdió el foco.');
    }
  });
}
