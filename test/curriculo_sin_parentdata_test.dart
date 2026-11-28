import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/controllers/mi_curriculo_controller.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/models/cv_models.dart';
import 'package:unimet_app/repositories/curriculo_repository.dart';
import 'package:unimet_app/views/curriculum/curriculum_screen.dart';
import 'package:unimet_app/views/data/sample_data.dart';
import 'package:unimet_app/views/models/rumbo_models.dart' show Logro;

class _CurriculoFalso implements CurriculoRepository {
  @override
  Future<MiCurriculo> miCurriculo() async => MiCurriculo(
        publico: true,
        token: 'tok',
        vistaPrevia: const CvData(nombre: 'Ana Pérez'),
        logros: [
          CvLogro(
            codigo: 'l1',
            reto: 'Reto uno',
            empresa: 'ACME',
            completadoEn: DateTime(2026, 1, 1),
            habilidades: ['Datos'],
          ),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// El Currículum del estudiante debe montarse sin errores de parent-data.
///
/// Regresión del commit 40f5cce: envolvió los `_Dato` en un `Wrap` y dejaron el
/// `Expanded` dentro. `Expanded` es un ParentDataWidget de `Flex`, y sobre un
/// `Wrap` (WrapParentData) falla:
///
/// - En debug: `Incorrect use of ParentDataWidget` (assert).
/// - En release: el `as FlexParentData` lanza un `TypeError` en CADA frame, y
///   el hilo principal se colapsa ("La página no responde").
///
/// El shell del estudiante monta el Currículum en su `IndexedStack`, así que el
/// error derribaba el Panel, Retos y Perfil a la vez. La empresa no tiene este
/// widget y por eso iba bien.
void main() {
  Future<void> montar(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          miCurriculoControllerProvider.overrideWith(
            (ref) => MiCurriculoController(_CurriculoFalso()),
          ),
          logrosProvider.overrideWith((ref) => const <Logro>[]),
          qrCodeUrlProvider.overrideWith((ref) => 'https://rumbo.test/cv/tok'),
        ],
        child: const MaterialApp(home: Scaffold(body: CurriculumScreen())),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }

  testWidgets('Currículum con datos, 762x428: sin error de parent-data',
      (tester) async {
    await montar(tester, const Size(762, 428));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Currículum con datos, 360x800 (móvil): sin error de parent-data',
      (tester) async {
    await montar(tester, const Size(360, 800));
    expect(tester.takeException(), isNull);
  });
}
