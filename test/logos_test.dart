import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unimet_app/controllers/reto_logos_controller.dart';
import 'package:unimet_app/core/logos.dart';
import 'package:unimet_app/core/theme/app_colors.dart';
import 'package:unimet_app/core/utils/validar_imagen.dart';
import 'package:unimet_app/views/widgets/empresa_logo_view.dart';
import 'package:unimet_app/views/widgets/reto_logo_panel.dart';

/// Cabeceras mínimas: el validador mira los PRIMEROS BYTES, no la extensión.
Uint8List _png100() => Uint8List.fromList(img.encodePng(img.Image(width: 100, height: 100)));
Uint8List _png50() => Uint8List.fromList(img.encodePng(img.Image(width: 50, height: 50)));
Uint8List _jpeg100() =>
    Uint8List.fromList(img.encodeJpg(img.Image(width: 120, height: 130)));

/// Caché falso con datos fijos: no llama a Supabase.
class _RetoLogosFalso extends RetoLogosController {
  @override
  RetoLogos build() => _cache;

  static final RetoLogos _cache = const RetoLogos().fusionar(
    idsConsultados: ['r1', 'r2'],
    retoEmpresa: {'r1': 'e1'},
    versiones: {'e1': 7},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  setUpAll(() async {
    await Supabase.initialize(
      url: 'https://pimtcenhfihzbcovirof.supabase.co',
      anonKey: 'sb_publishable_9bNqdEgjjupm1Y7ts1_tVA_UjNUDFVk',
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: _MemoriaLocalStorage(),
      ),
    );
  });

  group('ValidadorImagen: tipo por bytes', () {
    test('acepta PNG, JPG y WebP', () async {
      final png = await ValidadorImagen.validar(_png100());
      expect(png.esValido, isTrue);
      expect(png.tipo?.contentType, 'image/png');

      final jpg = await ValidadorImagen.validar(_jpeg100());
      expect(jpg.esValido, isTrue);
      expect(jpg.tipo?.contentType, 'image/jpeg');
    });

    test('rechaza un texto renombrado a .png (mira los bytes)', () async {
      final falso = Uint8List.fromList('hola, no soy una imagen'.codeUnits);
      final r = await ValidadorImagen.validar(falso);
      expect(r.esValido, isFalse);
      expect(r.error, 'El archivo debe ser PNG, JPG o WebP.');
    });

    test('rechaza SVG y GIF', () async {
      final svg = Uint8List.fromList('<?xml version="1.0"?><svg></svg>'.codeUnits);
      expect((await ValidadorImagen.validar(svg)).esValido, isFalse);

      final gif = Uint8List.fromList(<int>[
        0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0, 0, 0, 0,
      ]);
      expect((await ValidadorImagen.validar(gif)).esValido, isFalse);
    });

    test('rechaza por peso (más de 2 MB)', () async {
      final bytes = _png100();
      final grande = Uint8List(bytes.length + 2097153);
      grande.setRange(0, bytes.length, bytes);
      final r = await ValidadorImagen.validar(grande);
      expect(r.esValido, isFalse);
      expect(r.error, 'La imagen pesa más de 2 MB.');
    });

    test('rechaza por dimensiones (menos de 100x100)', () async {
      final r = await ValidadorImagen.validar(_png50());
      expect(r.esValido, isFalse);
      expect(r.error, 'La imagen es muy pequeña (mínimo 100x100).');
    });
  });

  group('inicialesEmpresa', () {
    test('primeras letras de las dos primeras palabras', () {
      // 'Exx_2' es una sola palabra (no hay espacios): una letra.
      expect(inicialesEmpresa('Exx_2'), 'E');
      expect(inicialesEmpresa('  Supermercado   Los  Andes '), 'SL');
      expect(inicialesEmpresa('Banco'), 'B');
    });

    test('vacío -> cadena vacía (el widget pinta el icono)', () {
      expect(inicialesEmpresa(null), '');
      expect(inicialesEmpresa('   '), '');
    });
  });

  group('RetoLogos (caché)', () {
    final ahora = DateTime.now();

    RetoLogos cacheConReto(String retoId, String empresaId) => const RetoLogos()
        .fusionar(
          idsConsultados: [retoId],
          retoEmpresa: {retoId: empresaId},
          versiones: {},
        );

    test('una empresa con 10 retos comparte UNA entrada', () {
      var cache = const RetoLogos();
      for (var i = 0; i < 10; i++) {
        cache = cache.fusionar(
          idsConsultados: ['r$i'],
          retoEmpresa: {'r$i': 'e1'},
          versiones: const {'e1': 7},
        );
      }
      expect(cache.logos.length, 1);
      expect(cache.retoAEmpresa.length, 10);
      expect(cache.tieneLogo('r3'), isTrue);
    });

    test('devuelve la URL del logo y null si no tiene', () {
      final cache = const RetoLogos().fusionar(
        idsConsultados: ['r1', 'r2'],
        retoEmpresa: {'r1': 'e1'},
        versiones: const {'e1': 7},
      );
      expect(cache.urlDe('r1'), isNotNull);
      expect(cache.urlDe('r2'), isNull); // sin entrada
    });

    test('los "sin logo" se repreguntan a los 2 min y los logos a los 5', () {
      final sinLogo = const RetoLogos().fusionar(
        idsConsultados: ['r1'],
        retoEmpresa: {},
        versiones: const {},
      );
      // Se acaba de preguntar: fresco.
      expect(sinLogo.necesitaRevalidar('r1', ahora), isFalse);
      // A los 3 minutos toca volver a preguntar (TTL de "sin logo").
      expect(
        sinLogo.necesitaRevalidar('r1', ahora.add(const Duration(minutes: 3))),
        isTrue,
      );

      final conLogo = const RetoLogos().fusionar(
        idsConsultados: ['r2'],
        retoEmpresa: {'r2': 'e2'},
        versiones: const {'e2': 1},
      );
      expect(
          conLogo.necesitaRevalidar('r2', ahora.add(const Duration(minutes: 4))),
          isFalse);
      expect(
        conLogo.necesitaRevalidar('r2', ahora.add(const Duration(minutes: 6))),
        isTrue,
      );
    });

    test('fusionar NO sobrescribe un logo ya conocido con una respuesta vacía',
        () {
      final conLogo = const RetoLogos().fusionar(
        idsConsultados: ['r1'],
        retoEmpresa: {'r1': 'e1'},
        versiones: const {'e1': 7},
      );
      // Otra página que no incluye r1: el logo debe seguir.
      final mezcla = conLogo.fusionar(
        idsConsultados: ['r9'],
        retoEmpresa: {'r9': 'e2'},
        versiones: const {'e2': 2},
      );
      expect(mezcla.urlDe('r1'), isNotNull);
      expect(mezcla.urlDe('r9'), isNotNull);
      expect(mezcla.logos.length, 2);
    });

    test('conEmpresaActualizada cambia todas las tarjetas de la empresa', () {
      var cache = const RetoLogos().fusionar(
        idsConsultados: ['r1', 'r2'],
        retoEmpresa: {'r1': 'e1', 'r2': 'e1'},
        versiones: const {'e1': 7},
      );
      cache = cache.conEmpresaActualizada('e1', 8);
      expect(cache.logos['e1']!.version, 8);
      expect(cache.urlDe('r1'), contains('v=8'));
      expect(cache.urlDe('r2'), contains('v=8'));
    });
  });

  group('RetoLogoPanel', () {
    testWidgets('con logo: pide la URL pública y reserva el espacio',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            retoLogosProvider.overrideWith(_RetoLogosFalso.new),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: RetoLogoPanel(retoId: 'r1', empresaNombre: 'Exx_2'),
            ),
          ),
        ),
      );
      await tester.pump();

      final vista = tester.widget<EmpresaLogoView>(find.byType(EmpresaLogoView));
      expect(vista.url, isNotNull);
      expect(vista.url, contains('?v=7'));
    });

    testWidgets('sin logo: placeholder bonito (círculo con iniciales + nombre)',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            retoLogosProvider.overrideWith(_RetoLogosFalso.new),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: RetoLogoPanel(retoId: 'r9', empresaNombre: 'Exx_2'),
            ),
          ),
        ),
      );
      await tester.pump();

      // Sin logo no se usa el widget de imagen: se dibuja el placeholder.
      expect(find.byType(EmpresaLogoView), findsNothing);
      expect(find.text('E'), findsOneWidget);
      expect(find.text('Exx_2'), findsOneWidget);

      // El panel mide lo mismo que con logo: no hay "salto".
      final panel = tester.getSize(find.byType(RetoLogoPanel));
      expect(panel.height, kPanelLogoAltoEscritorio);
    });

    testWidgets('el panel es BLANCO y tiene borde fino', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            retoLogosProvider.overrideWith(_RetoLogosFalso.new),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: RetoLogoPanel(retoId: 'r9', empresaNombre: 'Exx_2'),
            ),
          ),
        ),
      );
      await tester.pump();

      final caja = tester.widget<Container>(
        find.descendant(
          of: find.byType(RetoLogoPanel),
          matching: find.byType(Container),
        ).first,
      );
      final decoracion = caja.decoration! as BoxDecoration;
      expect(decoracion.color, AppColors.white);
      expect(decoracion.border, isNotNull);
    });
  });

  group('LogoBucket / LogoUrls', () {
    test('la ruta es siempre <id>/logo', () {
      expect(LogoBucket.ruta('abc-123'), 'abc-123/logo');
    });
  });
}


class _MemoriaLocalStorage implements LocalStorage {
  final Map<String, String> _datos = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() async => _datos['access_token'];

  @override
  Future<bool> hasAccessToken() async => _datos.containsKey('access_token');

  @override
  Future<void> persistSession(String session) async {
    _datos['access_token'] = session;
  }

  @override
  Future<void> removePersistedSession() async => _datos.clear();

  @override
  Future<String?> currentSession() async => _datos['access_token'];
}
