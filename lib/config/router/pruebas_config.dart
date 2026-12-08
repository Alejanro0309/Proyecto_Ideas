/// Banderas de la página de PRUEBAS.
///
/// Solo existen si se compila con `--dart-define=PRUEBAS=true`; en la
/// compilación normal la ruta no se registra y el código no entra en el build.
library;

const bool kPruebas = bool.fromEnvironment('PRUEBAS');
