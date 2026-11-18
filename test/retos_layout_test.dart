import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/core/theme/app_colors.dart';
import 'package:unimet_app/views/retos/widgets/retos_layout.dart';

void main() {
  Future<void> montar(WidgetTester tester, Size tamano) async {
    tester.view.physicalSize = tamano;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProfileProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: ThemeData(
            scaffoldBackgroundColor: AppColors.cream,
            colorScheme: ColorScheme.fromSeed(seedColor: AppColors.orange),
          ),
          home: const RetosLayout(child: SizedBox()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('El layout de retos (escritorio) trae el menú de cuenta',
      (tester) async {
    await montar(tester, const Size(1280, 900));

    expect(find.byTooltip('Cuenta'), findsOneWidget);
    // Las 4 pestañas están presentes y "Retos" es la activa.
    expect(find.text('Panel'), findsOneWidget);
    expect(find.text('Retos'), findsWidgets);
    expect(find.text('Currículum'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);

    await tester.tap(find.byTooltip('Cuenta'));
    await tester.pumpAndSettle();
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('Mi perfil'), findsOneWidget);
  });

  testWidgets('El layout de retos en móvil muestra la barra inferior',
      (tester) async {
    await montar(tester, const Size(360, 800));

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Panel'), findsOneWidget);
    expect(find.text('Retos'), findsOneWidget);
    expect(find.text('Currículum'), findsOneWidget);
    expect(find.byTooltip('Cuenta'), findsOneWidget);
  });
}
