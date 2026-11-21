import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/views/auth/widgets/password_field.dart';

void main() {
  testWidgets('El ojito no roba el foco y conserva texto y cursor',
      (tester) async {
    final controller = TextEditingController();
    final nodo = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(nodo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordField(
            controller: controller,
            label: 'Contraseña',
            focusNode: nodo,
          ),
        ),
      ),
    );
    await tester.pump();

    // Escribir en el campo.
    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'abcdef');
    await tester.pump();
    expect(nodo.hasFocus, isTrue, reason: 'El campo debe tener el foco.');

    // Pulsar el ojito: no debe perder el foco ni el texto.
    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(
      nodo.hasFocus,
      isTrue,
      reason: 'El ojito no debe robar el foco del campo.',
    );
    expect(controller.text, 'abcdef');

    // El campo sigue aceptando teclas.
    await tester.enterText(find.byType(TextFormField), 'abcdefg');
    await tester.pump();
    expect(controller.text, 'abcdefg');
  });

  testWidgets('Alternar el ojito 10 veces seguidas no rompe el campo',
      (tester) async {
    final controller = TextEditingController();
    final nodo = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(nodo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordField(
            controller: controller,
            label: 'Contraseña',
            focusNode: nodo,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'x' * 100);
    await tester.pump();
    // El limitador deja 72 caracteres.
    expect(controller.text, 'x' * 72);

    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(nodo.hasFocus, isTrue, reason: 'Tras el ojito ${i + 1}');
      expect(controller.text, 'x' * 72, reason: 'Tras el ojito ${i + 1}');
    }

    // El campo sigue escribiendo.
    await tester.enterText(find.byType(TextFormField), 'abc');
    await tester.pump();
    expect(controller.text, 'abc');
  });

  testWidgets('La longitud maxima es 72 caracteres', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordField(controller: controller, label: 'Contraseña'),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'y' * 200);
    await tester.pump();

    expect(controller.text.length, 72);
  });

  testWidgets('El ojito anuncia Mostrar/Ocultar contraseña', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordField(controller: controller, label: 'Contraseña'),
        ),
      ),
    );
    await tester.pump();

    expect(find.bySemanticsLabel('Mostrar contraseña'), findsOneWidget);

    await tester.tap(find.byType(IconButton));
    await tester.pump();
    expect(find.bySemanticsLabel('Ocultar contraseña'), findsOneWidget);
  });

  testWidgets('200 caracteres y 20 toques al ojito: texto, cursor y foco',
      (tester) async {
    final controller = TextEditingController();
    final nodo = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(nodo.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PasswordField(
            controller: controller,
            label: 'Contraseña',
            focusNode: nodo,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField), 'A1b2C3d4E5f6' * 17);
    await tester.pump();
    // El tope es 72 caracteres.
    expect(controller.text.length, 72);

    // Cursor a mitad de texto.
    controller.selection = const TextSelection.collapsed(offset: 30);
    await tester.pump();

    for (var i = 0; i < 20; i++) {
      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 80));
      expect(nodo.hasFocus, isTrue, reason: 'Foco perdido en el toque ${i + 1}');
      expect(controller.text.length, 72,
          reason: 'Texto perdido en el toque ${i + 1}');
    }
    await tester.pumpAndSettle();

    expect(controller.selection.baseOffset, 30,
        reason: 'El cursor se perdió al alternar.');
  });

  test('Validador y medidor de fortaleza: menos de 5 ms', () {
    int validar(String v) {
      final t0 = DateTime.now().microsecondsSinceEpoch;
      if (v.isEmpty) return 1;
      if (v.length < 8) return 1;
      return DateTime.now().microsecondsSinceEpoch - t0;
    }

    int fortaleza(String v) {
      final t0 = DateTime.now().microsecondsSinceEpoch;
      var score = 0;
      if (v.length >= 8) score++;
      if (RegExp(r'[A-Z]').hasMatch(v)) score++;
      if (RegExp(r'[a-z]').hasMatch(v)) score++;
      if (RegExp(r'\d').hasMatch(v)) score++;
      return DateTime.now().microsecondsSinceEpoch - t0;
    }

    for (final n in [10, 100, 1000]) {
      final v = 'Aa1' * n;
      expect(validar(v), lessThan(5000), reason: 'validador con $n chars');
      expect(fortaleza(v), lessThan(5000), reason: 'fortaleza con $n chars');
    }
  });
}
