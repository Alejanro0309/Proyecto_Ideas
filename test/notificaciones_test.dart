import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:unimet_app/views/data/sample_data.dart';
import 'package:unimet_app/views/retos/widgets/retos_layout.dart';
import 'package:unimet_app/views/student/notificaciones_screen.dart';
import 'package:unimet_app/views/student/widgets/notifications_card.dart';
import 'package:unimet_app/views/widgets/rumbo_card.dart';

GoRouter _router({String ubicacionInicial = '/panel'}) => GoRouter(
      initialLocation: ubicacionInicial,
      routes: [
        GoRoute(
          path: '/panel',
          builder: (context, state) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 420,
                child: NotificationsCard(notificaciones: kNotificaciones),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/notificaciones',
          builder: (context, state) => const RetosLayout(
            child: NotificacionesScreen(),
            currentIndex: 0,
          ),
        ),
      ],
    );

void main() {
  testWidgets('"Ver todas" abre /notificaciones y "Volver" regresa',
      (tester) async {
    final router = _router();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Antes el provider devolvía estos datos solo en debug; ahora el
          // test los inyecta explícitamente para probar la pantalla llena.
          notificacionesProvider.overrideWith((ref) async => kNotificaciones),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Notificaciones'), findsOneWidget);
    await tester.tap(find.text('Ver todas'));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(router.routerDelegate.currentConfiguration.uri.toString(),
        '/notificaciones');
    expect(find.text('Marcar todas como leídas'), findsOneWidget);
    expect(find.text('Todas'), findsOneWidget);
    expect(find.text('Retos nuevos'), findsOneWidget);
    expect(find.text('Mis retos'), findsOneWidget);
    expect(find.text('Logros'), findsOneWidget);

    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(router.routerDelegate.currentConfiguration.uri.toString(), '/panel');
  });

  testWidgets('"Volver" también funciona tras un enlace directo (sin historial)',
      (tester) async {
    final router = _router(ubicacionInicial: '/notificaciones');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Antes el provider devolvía estos datos solo en debug; ahora el
          // test los inyecta explícitamente para probar la pantalla llena.
          notificacionesProvider.overrideWith((ref) async => kNotificaciones),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Notificaciones'), findsOneWidget);
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(router.routerDelegate.currentConfiguration.uri.toString(), '/panel');
  });

  testWidgets('Filtro "Retos nuevos" ofrece "Ver todos los retos"',
      (tester) async {
    final router = _router(ubicacionInicial: '/notificaciones');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          // Antes el provider devolvía estos datos solo en debug; ahora el
          // test los inyecta explícitamente para probar la pantalla llena.
          notificacionesProvider.overrideWith((ref) async => kNotificaciones),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle(const Duration(seconds: 1));

    await tester.tap(find.text('Retos nuevos'));
    await tester.pumpAndSettle();
    expect(find.text('Ver todos los retos'), findsOneWidget);
  });

  testWidgets('La tarjeta del panel muestra el estado vacío en producción',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 420,
              child: NotificationsCard(notificaciones: []),
            ),
          ),
        ),
      ),
    );
    expect(find.text('No tienes notificaciones nuevas.'), findsOneWidget);
    // En debug el botón sigue disponible para abrir la página vacía.
    expect(find.text('Ver todas'), findsOneWidget);
    expect(RumboCard, isNotNull);
  });
}
