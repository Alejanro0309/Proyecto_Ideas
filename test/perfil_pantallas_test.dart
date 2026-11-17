import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/controllers/perfil_estudiante_controller.dart';
import 'package:unimet_app/controllers/providers.dart';
import 'package:unimet_app/core/theme/app_theme.dart';
import 'package:unimet_app/models/perfil_estudiante.dart';
import 'package:unimet_app/models/student_profile.dart';
import 'package:unimet_app/views/perfil/completar_perfil_screen.dart';
import 'package:unimet_app/views/screens/profile/profile_screen.dart';

PerfilEstudiante _perfil() => PerfilEstudiante.fromJson(const {
      'correo': 'luisa@u.co',
      'nombre': 'Luisa Mendoza',
      'telefono': '0412 1234567',
      'carrera': 'Ingeniería de Sistemas',
      'trimestre': 2,
      'ciudad': 'Caracas',
      'disponibilidad': '5_10',
      'bio': 'Estudiante de sistemas con ganas de aprender.',
      'fecha_nacimiento': '2004-01-30',
      'edad': 22,
      'carnet_registrado': true,
      'verificado': false,
      'onboarding_completado': true,
      'progreso': 89,
      'habilidades': [
        {'id': 1, 'nombre': 'Excel'},
      ],
    });

List<Carrera> _carreras() => const [
      Carrera(id: 1, nombre: 'Ingeniería de Sistemas'),
      Carrera(id: 2, nombre: 'Ingeniería Civil'),
      Carrera(id: 3, nombre: 'Psicología'),
      Carrera.otra,
    ];

List<HabilidadPerfil> _habilidades() => const [
      HabilidadPerfil(id: 1, nombre: 'Excel'),
      HabilidadPerfil(id: 2, nombre: 'SQL'),
    ];

StudentProfile _student() => StudentProfile(
      id: 'u1',
      email: 'luisa@correo.unimet.edu.ve',
      firstName: 'Luisa',
      lastName: 'Mendoza',
      rol: 'estudiante',
      tipoCuenta: 'estudiante',
      createdAt: DateTime(2026, 11, 11),
    );

List<Override> _overrides() => [
      perfilEstudianteProvider.overrideWith((ref) async => _perfil()),
      carrerasProvider.overrideWith((ref) async => _carreras()),
      habilidadesPerfilProvider.overrideWith((ref) async => _habilidades()),
      studentProfileProvider.overrideWith((ref) async => _student()),
    ];

void main() {
  testWidgets('Completa tu perfil: 7 preguntas, trimestre vacío y sin 0',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(),
        child: MaterialApp(
          theme: buildRumboTheme(),
          home: const CompletarPerfilScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('5 de 7 completadas'), findsOneWidget);
    expect(find.text('Elige tu trimestre'), findsOneWidget);
    expect(find.text('Trimestre 0'), findsNothing);

    // "Continuar" está deshabilitado mientras el trimestre esté vacío.
    final continuar = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(continuar.onPressed, isNull);

    // La lista se abre como hoja inferior y ofrece 1..14.
    await tester.ensureVisible(find.text('Elige tu trimestre'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elige tu trimestre'));
    await tester.pumpAndSettle();
    expect(find.text('Trimestre 1'), findsOneWidget);
    expect(find.text('Trimestre 0'), findsNothing);

    // La hoja es desplazable: se puede llegar hasta "Trimestre 14".
    await tester.scrollUntilVisible(
      find.text('Trimestre 14'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Trimestre 14'), findsOneWidget);
    await tester.tap(find.text('Trimestre 14'));
    await tester.pumpAndSettle();
    expect(find.text('6 de 7 completadas'), findsOneWidget);

    // Carrera con búsqueda: "sist" encuentra Ingeniería de Sistemas.
    await tester.ensureVisible(find.text('Elige tu carrera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elige tu carrera'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'sist');
    await tester.pumpAndSettle();
    expect(find.text('Ingeniería de Sistemas'), findsOneWidget);
    expect(find.text('1 carreras'), findsOneWidget);
  });

  testWidgets(
      'Mi perfil: título, carnet, pestañas, progreso y guardar deshabilitado',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(),
        child: MaterialApp(
          theme: buildRumboTheme(),
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mi perfil'), findsOneWidget);
    expect(find.text('Carnet registrado'), findsOneWidget);
    expect(find.text('89%'), findsOneWidget);
    expect(find.text('1. Lo básico'), findsOneWidget);
    expect(find.text('2. Habilidades y tiempo'), findsOneWidget);
    expect(find.text('3. Sobre ti'), findsOneWidget);
    expect(find.text('Universidad Metropolitana'), findsOneWidget);
    expect(find.text('Miembro desde 11/11/2026'), findsOneWidget);

    // Sin cambios no se puede guardar.
    final boton = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(boton.onPressed, isNull);

    // Pestaña 3: tarjeta de carnet sin números.
    await tester.ensureVisible(find.text('3. Sobre ti'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('3. Sobre ti'));
    await tester.pumpAndSettle();
    expect(find.text('Tu carnet'), findsOneWidget);
    expect(find.text('Aún no registrado'), findsNothing);
  });

  testWidgets('Mi perfil en 1280 px no se desborda', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(),
        child: MaterialApp(
          theme: buildRumboTheme(),
          home: const Scaffold(body: ProfileScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final ex = tester.takeException();
    expect(ex, isNull);
    expect(find.text('Mi perfil'), findsOneWidget);
  });
}
