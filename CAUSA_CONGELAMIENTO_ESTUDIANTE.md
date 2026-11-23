# CAUSA_REAL: el estudiante se congela en Netlify

Fecha: 2026-11-22 · App: `unimet_app` (Flutter web) · Solo frontend.

## Resumen

El congelamiento es un **bucle de reconexión de Realtime** que solo se ejecuta
en release y solo cuando la suscripción a los canales FALLA. El build que
publica Netlify es el commit `81d9f69` (14-nov) y en ese código el reintento no
tenía tope ni espera. Los 48 commits con el arreglo están en local, sin desplegar.

El campo de contraseña es el mismo cuento: en `81d9f69` el login NO usa
`PasswordField` y el `PasswordField` de ese commit aún llevaba el limitador de
longitud. Por eso "antes estaba arreglado y ahora no": nunca se llegó a publicar
el arreglo.

## El mecanismo

`lib/core/realtime/realtime_sync.dart` (build desplegado):

```dart
void _alCambiarEstado(status, error) {
  if (status == subscribed) { ...; return; }
  _activarSondeo();
}

void _activarSondeo() {
  if (!_sondeando) { ...; Timer.periodic(45 s, () { ...; _reintentarCanales(); }); return; }
  _reintentarCanales();          // <-- REENTRADA INMEDIATA
}

void _reintentarCanales() { ...; _canales.clear(); _abrirCanales(userId); }
```

Cadena con la suscripción fallando:

    subscribe error -> _alCambiarEstado -> _activarSondeo (ya sondeando)
    -> _reintentarCanales -> _abrirCanales (4 canales + 4 removeChannel)
    -> subscribe error -> ... sin esperar nada entre intentos

Cada vuelta abre 4 canales y programa otro `Timer` de vigilancia de 45 s. El
hilo de UI no se despeja y Chrome muestra "La página no responde".

Y encadena con el Panel: `lib/views/student/panel_screen.dart:37` escucha
Realtime y en cada evento hace `ref.invalidate` de 4 providers.

## Por qué solo estudiantes y solo Netlify

- **Solo estudiantes:** el bucle solo salta si la suscripción FALLA. La cuenta
  de empresa sí recibe los cambios (no entra al camino de error); el estudiante
  recibe el error (publicación de Realtime o RLS sobre `retos`,
  `reto_postulaciones`, `reto_aceptaciones`, `logros`). Por eso "Reconectando…".
- **Solo Netlify:** en `flutter run` (debug) los `assert` del ciclo lo delatan
  antes y el build que se publica es release. Además, el build desplegado es el
  viejo.

## Evidencia

### Aislamiento con la misma cuenta (carlos), release servido en local

| build | resultado |
|---|---|
| desplegado `81d9f69` (sin tope) | **SE CONGELA**: 8/8 intentos con `Runtime.evaluate` agotado |
| desplegado + UNA sola línea (no reentrar) | no se congela: 0/10, 30 s respondiendo |
| actual local (con tope) | no se congela: 0/6, 18 s |

El cambio de una sola línea (`_reintentarCanales()` -> `return;` en ese punto)
hace desaparecer el congelamiento: la causa es el reintento inmediato.

### Código

```
git show origin/feature/frontend:lib/core/realtime/realtime_sync.dart
  159: void _activarSondeo() {
  171:   _reintentarCanales();     # reentrada
  grep -c _reintentosSeguidos -> 0   # no existe el tope
```

### Test guardián

`test/realtime_sin_bucle_test.dart`: falla contra el código del build desplegado
(3 fallos) y pasa contra el arreglado.

### Commits

- `35bc1e7` introdujo el reintento sin tope.
- `81d9f69` (14-nov) es el último desplegado y lo incluye.
- `52d7718` puso el tope; `ff3bcc9` cambió el reintento periódico por espera
  creciente (1, 2, 4, 8, 16, 32, 60 s) con tope de 7 intentos y sondeo de datos.
  Ninguno de los dos está desplegado.

## Regla para que no se repita

1. **Nunca reintentar desde el callback de error.** El reintento lo dispara solo
   un temporizador.
2. **Espera creciente con techo** (1, 2, 4... 60 s), no un `Timer.periodic` fijo
   ni un reintento inmediato.
3. **Tope de intentos**; al llegar, solo el sondeo de datos (que no toca canales).
4. **Un solo conjunto de canales por usuario**, cerrado al salir de la cuenta.
5. **Nada de `setState` ni `ref.invalidate` en `build`**: el Panel invalida dentro
   del listener de Realtime, no al construir.
6. **El router se crea una vez** y su `redirect` es puro: nunca devuelve la
   ubicación actual ni recarga datos.
7. **Los eventos de sesión del MISMO usuario no invalidan nada** (solo al cambiar
   de cuenta).

## Lista de verificación antes de CADA despliegue

1. `flutter build web --release --dart-define=BUILD_ID=<hash>-<fecha>`
   (si se despliega por CLI; si es arrastrando la carpeta, compilar con el sello
   a mano).
2. Servir `build/web` en local y recorrer en incógnito las pantallas de
   estudiante (3 estados) y de empresa.
3. Consola sin errores y con el sello: `RUMBO build <hash>-<fecha>`.
4. En reposo, sin peticiones en bucle (Realtime en su sondeo de 45 s y los
   logos en su TTL; nada continuo).
5. Confirmar en Netlify que el despliegue nuevo está activo (deploys tienen
   enlace permanente: poder volver al anterior con un clic).
6. Verificar que lo publicado no lleva `PERF_LOG` ni otra instrumentación.

## Lo que NO se pudo comprobar

- Netlify: el sitio está protegido ("This site is private"); no se hicieron
  T4–T7 ni la búsqueda por despliegues.
- Chrome de Android real: el congelamiento se reprodujo en Chrome de PC con el
  build de release servido en local.
- El service worker / extensiones: no se aislaron.
