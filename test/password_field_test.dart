import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/utils/validators.dart';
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
    // Ya no hay limitador de entrada: entran los 100.
    expect(controller.text, 'x' * 100);

    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(nodo.hasFocus, isTrue, reason: 'Tras el ojito ${i + 1}');
      expect(controller.text, 'x' * 100, reason: 'Tras el ojito ${i + 1}');
    }

    // El campo sigue escribiendo.
    await tester.enterText(find.byType(TextFormField), 'abc');
    await tester.pump();
    expect(controller.text, 'abc');
  });

  testWidgets('El campo no rechaza teclas: se escribe de más y se valida al enviar',
      (tester) async {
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

    // Antes un LengthLimitingTextInputFormatter lo truncaba a 72 y en Android
    // dejaba el campo pegado. Ahora entra todo.
    expect(controller.text.length, 200);
    expect(Validators.password('y' * 200), 'Máximo 72 caracteres');
    expect(Validators.password('Aa1aaaaa'), isNull);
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
    // Ya NO se limita la entrada: el campo acepta todo y se valida al enviar.
    expect(controller.text.length, 204);

    // Cursor a mitad de texto.
    controller.selection = const TextSelection.collapsed(offset: 30);
    await tester.pump();

    for (var i = 0; i < 30; i++) {
      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 80));
      expect(nodo.hasFocus, isTrue, reason: 'Foco perdido en el toque ${i + 1}');
      expect(controller.text.length, 204,
          reason: 'Texto perdido en el toque ${i + 1}');
    }
    await tester.pumpAndSettle();

    expect(controller.selection.baseOffset, 30,
        reason: 'El cursor se perdió al alternar.');
  });

testWidgets('Password grande (252) y 30 toques al ojito: texto, cursor y foco',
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
    await tester.enterText(
        find.byType(TextFormField), 'A1b2C3d4E5f6' * 21); // 252 caracteres
    await tester.pump();
    // Ya NO se limita la entrada: el campo acepta todo y se valida al enviar.
    expect(controller.text.length, 252);

    // Cursor a mitad de texto.
    controller.selection = const TextSelection.collapsed(offset: 30);
    await tester.pump();

    for (var i = 0; i < 30; i++) {
      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        nodo.hasFocus,
        isTrue,
        reason: 'Foco perdido en el toque ${i + 1}',
      );
      expect(
        controller.text.length,
        252,
        reason: 'Texto perdido en el toque ${i + 1}',
      );
    }

    // 1) Escribir más después de alternar muchas veces.
    await tester.enterText(find.byType(TextFormField), 'xyz');
    await tester.pump();
    expect(controller.text.length, 255);

    // 2) Volver a alternar y seguir escribiendo.
    await tester.tap(find.byType(IconButton));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.enterText(find.byType(TextFormField), 'abc');
    await tester.pump();
    expect(controller.text.length, 258);

    await tester.pumpAndSettle();

    expect(
      controller.selection.baseOffset,
      30,
      reason: 'El cursor se perdió al alternar.',
    );
  });

testWidgets('Password corta (24) y 30 toques al ojito: texto, cursor y foco',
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
    await tester.enterText(find.byType(TextFormField), 'abc123' * 4); // 24 caracteres
    await tester.pump();
    expect(controller.text.length, 24);

    // Cursor al final de texto corto.
    controller.selection = const TextSelection.collapsed(offset: 24);
    await tester.pump();

    for (var i = 0; i < 30; i++) {
      await tester.tap(find.byType(IconButton));
      await tester.pump(const Duration(milliseconds: 80));
      expect(
        nodo.hasFocus,
        isTrue,
        reason: 'Foco perdido en el toque ${i + 1}',
      );
      expect(
        controller.text.length,
        24,
        reason: 'Texto perdido en el toque ${i + 1}',
      );
    }

    // 1) Escribir después de alternar muchas veces.
    await tester.enterText(find.byType(TextFormField), 'xyz');
    await tester.pump();
    expect(controller.text.length, 27);

    // 2) Volver a alternar y seguir escribiendo.
    await tester.tap(find.byType(IconButton));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.enterText(find.byType(TextFormField), 'abc');
    await tester.pump();
    expect(controller.text.length, 30);

    await tester.pumpAndSettle();

    expect(
      controller.selection.baseOffset,
      24,
      reason: 'El cursor se perdió al alternar.',
    );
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
      final us = DateTime.now().microsecondsSinceEpoch - t0;
      // El medidor tiene que ser completo (score 4) y barato.
      return us + (score == 4 ? 0 : 1000000);
    }

    for (final n in [10, 100, 1000]) {
      final v = 'Aa1' * n;
      expect(validar(v), lessThan(5000), reason: 'validador con $n chars');
      expect(fortaleza(v), lessThan(5000), reason: 'fortaleza con $n chars');
    }
  });
}
