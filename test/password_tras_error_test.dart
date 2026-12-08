import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:unimet_app/controllers/auth_controller.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/services/auth_service.dart';
import 'package:unimet_app/views/auth/widgets/auth_card.dart';
import 'package:unimet_app/views/auth/widgets/password_field.dart';

/// Servicio de autenticación que SIEMPRE falla con credenciales inválidas.
/// No toca la red y no contiene credenciales reales.
class _AuthQueFalla implements AuthService {
  @override
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    throw AuthException('Invalid login credentials');
  }

  @override
  Stream<AuthState> get authStateChanges => const Stream<AuthState>.empty();

  @override
  User? get currentUser => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'Tras un ingreso fallido el campo de contraseña sigue escribible 20 veces',
    (tester) async {
      tester.view.physicalSize = const Size(1000, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = _AuthQueFalla();
      late WidgetRef ref;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [authServiceProvider.overrideWithValue(auth)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, watchRef, _) {
                  ref = watchRef;
                  final estado = watchRef.watch(authControllerProvider);
                  return AuthCard(
                    isRegisterMode: false,
                    onToggleMode: () {},
                    isLoading: estado.status == AuthStatus.loading,
                    errorMessage: null,
                    onForgotPassword: () {},
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final password = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Contraseña',
      );
      final correo = find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == 'Correo',
      );
      expect(password, findsOneWidget);
      expect(correo, findsOneWidget);

      const clave = 'claveincorrecta1'; // 16 caracteres, incorrecta a propósito.

      for (var intento = 0; intento < 20; intento++) {
        await tester.enterText(correo, 'nadie@correo.unimet.edu.ve');
        await tester.enterText(password, clave);
        await tester.pumpAndSettle();

        // Alternar el ojito antes de enviar (variante del bug).
        final ojo = find.bySemanticsLabel(
          RegExp('Mostrar contraseña|Ocultar contraseña'),
        );
        if (ojo.evaluate().isNotEmpty) {
          await tester.tap(ojo.first);
          await tester.pumpAndSettle();
        }

        await tester.tap(find.text('Ingresar'));
        await tester.pumpAndSettle();

        // El aviso rojo aparece, pero el campo NO se deshabilita ni se lee solo.
        expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
        final campo = tester.widget<TextField>(password);
        expect(campo.enabled, isNot(false), reason: 'intento $intento');
        expect(campo.readOnly, isNot(true), reason: 'intento $intento');

        // La bandera de carga SIEMPRE vuelve a false, también con error.
        expect(
          ref.read(authControllerProvider).status,
          isNot(AuthStatus.loading),
          reason: 'intento $intento',
        );

        // Se puede escribir y borrar sin recargar, y el texto se conserva.
        await tester.enterText(password, '${clave}X');
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(password).controller!.text,
          '${clave}X',
          reason: 'intento $intento',
        );
        await tester.enterText(password, clave);
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(password).controller!.text,
          clave,
          reason: 'intento $intento',
        );
      }

      // El widget compartido sigue siendo el único campo de contraseña.
      expect(find.byType(PasswordField), findsOneWidget);
    },
  );
}
