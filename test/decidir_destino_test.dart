import 'package:flutter_test/flutter_test.dart';
import 'package:unimet_app/config/router/decidir_destino.dart';
import 'package:unimet_app/config/router/rutas.dart';

/// Atajo para no repetir los valores por defecto.
String? decidir({
  required String ubicacion,
  bool haySesion = true,
  String? rol = 'estudiante',
  bool perfilCargando = false,
  bool verificado = false,
  bool carnetRegistrado = false,
  bool onboardingCompletado = false,
}) =>
    decidirDestino(
      ubicacion: ubicacion,
      haySesion: haySesion,
      rol: rol,
      perfilCargando: perfilCargando,
      verificado: verificado,
      carnetRegistrado: carnetRegistrado,
      onboardingCompletado: onboardingCompletado,
    );

void main() {
  group('rutas públicas', () {
    for (final u in [
      '/landing',
      '/login',
      '/register',
      '/cv',
      '/cv/abc',
      '/verificar',
      '/verificar/RB-004A07A1559B',
    ]) {
      test('$u se abre sin sesión', () {
        expect(decidir(ubicacion: u, haySesion: false), isNull);
      });
    }
  });

  group('sin sesión', () {
    test('una ruta de estudiante manda a login', () {
      expect(decidir(ubicacion: '/panel', haySesion: false), '/login');
      expect(decidir(ubicacion: '/retos', haySesion: false), '/login');
      expect(decidir(ubicacion: '/profile', haySesion: false), '/login');
      expect(decidir(ubicacion: '/completar-perfil', haySesion: false),
          '/login');
      expect(decidir(ubicacion: '/scanner', haySesion: false), '/login');
    });

    test('las rutas de empresa no tienen puerta de sesión', () {
      expect(decidir(ubicacion: '/empresa', haySesion: false), isNull);
      expect(decidir(ubicacion: '/empresa/retos', haySesion: false), isNull);
      expect(decidir(ubicacion: '/revisiones', haySesion: false), isNull);
    });
  });

  group('perfil cargando', () {
    test('no redirige (evita bucles)', () {
      expect(
        decidir(ubicacion: '/panel', perfilCargando: true),
        isNull,
      );
      expect(
        decidir(ubicacion: '/completar-perfil', perfilCargando: true),
        isNull,
      );
    });
  });

  group('estudiante sin carnet', () {
    test('cae en el escáner desde cualquier ruta de la app', () {
      expect(decidir(ubicacion: '/panel'), '/scanner');
      expect(decidir(ubicacion: '/retos'), '/scanner');
      expect(decidir(ubicacion: '/retos/abc'), '/scanner');
      expect(decidir(ubicacion: '/curriculum'), '/scanner');
      expect(decidir(ubicacion: '/profile'), '/scanner');
      expect(decidir(ubicacion: '/escanear'), '/scanner');
    });

    test('si ya está en el escáner, no se mueve', () {
      expect(decidir(ubicacion: '/scanner'), isNull);
      expect(decidir(ubicacion: '/scan-result'), isNull);
    });

    test('no puede saltarse el carnet hacia el onboarding', () {
      expect(decidir(ubicacion: '/completar-perfil'), '/scanner');
    });
  });

  group('estudiante con carnet pero sin onboarding', () {
    const entradas = ['/panel', '/retos', '/profile', '/home'];

    for (final u in entradas) {
      test('$u -> /completar-perfil', () {
        expect(
          decidir(ubicacion: u, carnetRegistrado: true),
          '/completar-perfil',
        );
      });
    }

    test('si ya está en /completar-perfil, se queda (F5 lo mantiene)', () {
      expect(
        decidir(ubicacion: '/completar-perfil', carnetRegistrado: true),
        isNull,
      );
    });

    test('verificado sin onboarding también va a /completar-perfil', () {
      expect(
        decidir(ubicacion: '/panel', verificado: true),
        '/completar-perfil',
      );
    });

    test('si vuelve del escáner, pasa al onboarding', () {
      expect(
        decidir(ubicacion: '/scanner', carnetRegistrado: true),
        '/completar-perfil',
      );
    });
  });

  group('estudiante completo', () {
    const completo = (
      carnetRegistrado: true,
      onboardingCompletado: true,
    );

    test('navega normal por la app', () {
      expect(
        decidir(
          ubicacion: '/panel',
          carnetRegistrado: completo.carnetRegistrado,
          onboardingCompletado: completo.onboardingCompletado,
        ),
        isNull,
      );
      expect(
        decidir(
          ubicacion: '/retos/abc',
          carnetRegistrado: true,
          onboardingCompletado: true,
        ),
        isNull,
      );
    });

    test('si está en una pantalla previa, vuelve al panel', () {
      expect(
        decidir(
          ubicacion: '/completar-perfil',
          carnetRegistrado: true,
          onboardingCompletado: true,
        ),
        '/panel',
      );
      expect(
        decidir(
          ubicacion: '/scanner',
          verificado: true,
          onboardingCompletado: true,
        ),
        '/panel',
      );
    });
  });

  group('empresa y admin', () {
    test('empresa no entra a rutas de estudiante', () {
      expect(decidir(ubicacion: '/panel', rol: 'empresa'), '/empresa');
      expect(decidir(ubicacion: '/retos', rol: 'empresa'), '/empresa');
      expect(decidir(ubicacion: '/profile', rol: 'empresa'), '/empresa');
      expect(
        decidir(ubicacion: '/completar-perfil', rol: 'empresa'),
        '/empresa',
      );
      expect(decidir(ubicacion: '/scanner', rol: 'empresa'), '/empresa');
    });

    test('admin va a revisiones', () {
      expect(decidir(ubicacion: '/panel', rol: 'admin'), '/revisiones');
    });

    test('en SU pantalla no se redirige', () {
      expect(decidir(ubicacion: '/empresa', rol: 'empresa'), isNull);
      expect(decidir(ubicacion: '/empresa/retos', rol: 'empresa'), isNull);
      expect(decidir(ubicacion: '/revisiones', rol: 'admin'), isNull);
    });

    test('el rol pesa aunque el perfil esté cargando', () {
      expect(
        decidir(ubicacion: '/panel', rol: 'empresa', perfilCargando: true),
        '/empresa',
      );
    });
  });

  group('constantes de ruta', () {
    test('la ruta nueva existe', () {
      expect(AppRoutes.completarPerfil, '/completar-perfil');
    });
  });
}
