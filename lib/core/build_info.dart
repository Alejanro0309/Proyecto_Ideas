/// Sello de compilación de la app.
///
/// Se pasa al compilar con `--dart-define=BUILD_ID=<hash corto>-<fecha>`:
///
/// ```bash
/// flutter build web --release --dart-define=BUILD_ID=7e6666d-2026-11-22
/// ```
///
/// Se imprime UNA sola vez al arrancar, en la consola (`main`), para poder
/// confirmar en cada sitio (local, Netlify, APK) qué código está corriendo.
/// No aparece en la interfaz: es información de depuración para quien publica.
const String buildId = String.fromEnvironment(
  'BUILD_ID',
  defaultValue: 'sin-sello',
);

/// true cuando la compilación recibió su sello.
const bool buildIdPresente = buildId != 'sin-sello';

/// Texto listo para imprimir en la consola: "RUMBO build 7e6666d-2026-11-22".
String get buildIdTexto => 'RUMBO build $buildId';
