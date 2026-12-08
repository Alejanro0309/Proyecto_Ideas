import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/views/widgets/empresa_logo_view.dart';

/// Cliente que falla siempre: forces al `errorBuilder` del logo sin red real.
class _ClienteQueFalla implements HttpClient {
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    throw const SocketException('fallo de red simulado');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Un logo que no se puede cargar NO debe dejar la pantalla en bucle.
///
/// Regresión real (Netlify, release): `errorBuilder` llamaba a `setState`
/// cuando se acababan los reintentos. Como `errorBuilder` se ejecuta durante
/// el build, en debug saltaba "setState() called during build" y en release
/// (sin asserts) se convertía en un rebuild infinito que pegaba la pestaña.
void main() {
  testWidgets('Logo que falla: no hay setState durante build ni bucle',
      (tester) async {
    debugNetworkImageHttpClientProvider = _ClienteQueFalla.new;

    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: EmpresaLogoView(
              url: 'https://ejemplo.invalid/logo.png',
              nombreEmpresa: 'Empresa Demo',
              tamano: 64,
            ),
          ),
        ),
      ),
    );

    // 2 s (primer reintento) + 6 s (segundo) + margen.
    final excepciones = <Object>[];
    for (var i = 0; i < 110; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final ex = tester.takeException();
      if (ex != null) {
        excepciones.add(ex);
        break;
      }
    }

    // Se retira AQUÍ (no en un tearDown): si queda puesto, el binding lo
    // detecta como "variable de painting cambiada" y falla el test.
    debugNetworkImageHttpClientProvider = null;

    expect(
      excepciones,
      isEmpty,
      reason: 'Un logo que falla no debe provocar rebuilds en bucle.',
    );
    // Al acabarse los reintentos se ve el placeholder con las iniciales.
    expect(find.text('ED'), findsOneWidget);
  });
}
