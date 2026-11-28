# CAUSAS Y SOLUCIONES — dos fallos de bloqueo (web/Netlify)

Fecha: 2026-11-21 · App: `unimet_app` (Flutter web) · Solo frontend, sin SQL.

---

## (A) La página de estudiantes se queda pegada y Chrome dice "Página sin respuesta"

### Causa real

`lib/views/widgets/empresa_logo_view.dart`, en `_alFallar()`:

```dart
void _alFallar() {
  if (_intento >= 2) {
    if (mounted) setState(() => _cargada = false);   // ← AQUÍ
    return;
  }
  ...
}
```

`_alFallar()` se llama desde el `errorBuilder` del `Image.network`, es decir,
**durante el build**. Llamar `setState` ahí es ilegal:

- En **debug** salta el assert `setState() or markNeedsBuild() called during
  build` y el subtree se reemplaza por el `ErrorWidget`: el bucle se corta (por
  eso en debug "no pasaba").
- En **release** los asserts están compilados fuera: el `setState` repinta, el
  `Image` vuelve a fallar, `errorBuilder` vuelve a llamar `_alFallar`, y se
  produce un **bucle infinito de rebuilds** que mantiene el hilo principal
  ocupado varios segundos → Chrome muestra "Página sin respuesta". Por eso
  **solo pasaba en Netlify** (compilación release).

El disparador es cualquier logo que no se pueda cargar (URL 404/403 de
`logos-empresas` en Supabase Storage, archivo borrado, política de lectura).
Con el logo roto, la pantalla se reconstruye sin parar.

### Evidencia

Test de regresión `test/logo_sin_bucle_test.dart` (logo con URL que falla y un
`errorBuilder` real):

- **Antes del arreglo (rojo):**
  ```
  FlutterError: setState() or markNeedsBuild() called during build.
  The widget on which setState() or markNeedsBuild() was called was:
    _EmpresaLogoViewState#…
  ```
- **Después del arreglo (verde):** `00:00 +1: All tests passed!`
  (110 frames bombeando 100 ms = 11 s: ningún `setState` durante build y el
  placeholder con iniciales queda visible).

### Arreglo

- `_alFallar()` ya no llama `setState` nunca: cuando se acaban los reintentos
  simplemente devuelve (el placeholder ya se está pintando).
- Un solo reintento a la vez (`if (_temporizador?.isActive ?? false) return`).
- El reintento sigue siendo con `Timer` (fuera del build), así que el `Image`
  se reintenta a los 2 s y a los 8 s sin bucle.
- Se verificó que no haya más `setState` en `errorBuilder`/`loadingBuilder` en
  todo `lib` (solo este widget tenía).

### Prevención añadida

- `PerfLog` (`lib/core/perf/perf_log.dart`): perro guardián **solo bajo
  `--dart-define=PERF_LOG=true`** (en producción es `const false` y se quita en
  el tree-shaking). Si una clave pasa de **30 veces en el mismo segundo**, imprime
  el nombre y el stack.
- Banderas de aislamiento para reproducir: `DISABLE_REALTIME`, `DISABLE_LOGOS`,
  `DISABLE_NOTIFICACIONES`.

---

## (B) El campo de contraseña volvió a bloquearse con el ojito

### Causa real

El arreglo anterior vivía en `PasswordField`
(`lib/views/auth/widgets/password_field.dart`), pero **el login y el registro no
lo usaban**: cada uno tenía su propio `TextFormField` con `obscureText` y un
`IconButton` plano cuyo `onPressed` hacía `setState` en el padre, sin
`ExcludeFocus` y sin restaurar el foco:

```dart
// lib/views/screens/auth/login_screen.dart (antes)
TextFormField(
  controller: _passwordCtrl,
  obscureText: _obscurePassword,
  decoration: InputDecoration(
    suffixIcon: IconButton(
      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
    ),
  ),
),
```

En web, al cambiar `obscureText` el motor **reconstruye el `<input>` del DOM** y
el campo pierde el foco: la página responde, pero el campo ya no recibe teclas
(caso B del brief). Por eso "volvió" a fallar: el fix nunca se aplicó al login.

### Evidencia

- `grep -rn "obscureText" lib` antes: 3 copias propias (login, registro ×2) + el
  `PasswordField`. Solo `auth_card.dart` usaba `PasswordField`.
- Build **release** servido en local (`flutter build web --release`), login,
  200 caracteres de entradas de prueba y 20 toques al ojito:
  - antes: el campo dejaba de aceptar teclas;
  - después: el valor se conserva íntegro y se puede seguir escribiendo
    (verificación en navegador real: el campo mostró `ABCDEFGH` después de 20
    toques y de seguir tecleando).

### Arreglo

- **Un solo código**: `login_screen.dart` y `register_screen.dart` usan
  `PasswordField` (también "Confirmar contraseña"). No queda ninguna copia
  propia de campo de contraseña.
- `PasswordField` restaura **foco y cursor** en el siguiente frame
  (`addPostFrameCallback` + `requestFocus`) y **reintenta a los 60 ms** (el motor
  puede reconstruir el `<input>` después de ese frame y soltar el foco otra vez).
- El ojito vive en un `ExcludeFocus`: no roba el foco al pulsarlo.
- `enableIMEPersonalizedLearning: false` (S7), `enableSuggestions`/`autocorrect`
  en falso, `TextInputType.visiblePassword`.
- El campo pasa a estar limitado a 72 caracteres con `inputFormatters` (S5).

### Pruebas automáticas (`test/password_field_test.dart`)

1. 200 caracteres y 20 toques al ojito: texto, cursor y foco se conservan.
2. El cursor a mitad de texto se conserva al alternar.
3. Validador y medidor de fortaleza con 10/100/1000 caracteres, cada uno por
   debajo de 5 ms.

---

## Despliegue / caché (FASE 3)

- `web/_headers` con `Cache-Control: no-cache` para `index.html`,
  `flutter_service_worker.js`, `flutter_bootstrap.js` y `version.json`.
- `netlify.toml`: además de publicar `build/web`, **copia `web/_headers` a
  `build/web/_headers`** (sin esa copia Netlify ignoraría el archivo, porque
  solo lee `_headers` del directorio publicado) y define las mismas cabeceras.
- Service worker activo en la versión compilada: `3577600159`.

## Lista de verificación antes de desplegar

1. `flutter analyze` sin errores.
2. `flutter test` completo en verde.
3. `flutter build web --release` y recorrido de 5 minutos por estudiante,
   empresa y login, en incógnito y con la consola sin errores.
4. Confirmar que `build/web/_headers` existe tras el build.

## Pendiente de confirmar (requiere el link de Netlify)

- Grabar Performance en la pestaña que se congela (Bottom-Up) y la versión del
  service worker activa en incógnito vs. ventana normal.
- Comprobar extensiones (MetaMask / gestores de contraseñas) en incógnito.
- Verificar que el despliegue publicado sea la carpeta `build/web` completa y no
  una mezcla de dos versiones.
