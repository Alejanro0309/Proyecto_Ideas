import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/core/theme/breakpoints.dart';
import 'package:unimet_app/models/student_profile.dart';
import 'package:unimet_app/views/widgets/adaptive_nav.dart';

const destinos = [
  AdaptiveNavDestination(
    label: 'Panel',
    icon: Icons.dashboard_outlined,
    path: '/panel',
  ),
  AdaptiveNavDestination(
    label: 'Retos',
    icon: Icons.search,
    path: '/retos',
  ),
  AdaptiveNavDestination(
    label: 'Currículum',
    icon: Icons.workspace_premium_outlined,
    path: '/curriculum',
  ),
  AdaptiveNavDestination(
    label: 'Perfil',
    icon: Icons.person_outline,
    path: '/perfil',
  ),
];

final _perfil = StudentProfile(
  id: 'u1',
  email: 'ana@correo.unimet.edu.ve',
  firstName: 'Ana',
  lastName: 'Pérez',
  rol: 'estudiante',
  createdAt: DateTime(2026, 1, 1),
);

void main() {
  test('Breakpoints: tres franjas', () {
    expect(Breakpoints.deAncho(320), TipoPantalla.compacto);
    expect(Breakpoints.deAncho(599), TipoPantalla.compacto);
    expect(Breakpoints.deAncho(600), TipoPantalla.medio);
    expect(Breakpoints.deAncho(1023), TipoPantalla.medio);
    expect(Breakpoints.deAncho(1024), TipoPantalla.ancho);
    expect(Breakpoints.deAncho(1280), TipoPantalla.ancho);
  });

  testWidgets('La barra superior (medio/ancho) trae el menú de cuenta',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProfileProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: AdaptiveNav(
              destinations: destinos,
              currentIndex: 0,
              onDestinationSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Cuenta'), findsOneWidget);
    expect(find.text('Panel'), findsOneWidget);
    expect(find.text('Retos'), findsOneWidget);
  });

  testWidgets('En compacto la barra superior es la compacta con el menú',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProfileProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: Scaffold(body: BarraSuperiorCompacta()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Cuenta'), findsOneWidget);
    expect(find.text('Panel'), findsNothing,
        reason: 'en compacto los destinos van en la barra inferior');
  });

  testWidgets('La barra inferior emite el índice y muestra el contador',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    int? recibido;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProfileProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          home: Scaffold(
            bottomNavigationBar: NavInferior(
              destinations: destinos,
              currentIndex: 0,
              onDestinationSelected: (i) => recibido = i,
              badgeIndex: 1,
              badgeCount: 3,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.text('Retos'));
    await tester.pumpAndSettle();
    expect(recibido, 1);
  });

  testWidgets('El menú de cuenta muestra nombre, correo y las dos acciones',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: BarraSuperiorCompacta()),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studentProfileProvider.overrideWith((ref) async => _perfil),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Cuenta'));
    await tester.pumpAndSettle();

    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('ana@correo.unimet.edu.ve'), findsOneWidget);
    expect(find.text('Mi perfil'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('¿Cerrar sesión?'), findsNothing);
  });
}
