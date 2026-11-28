# CAUSA_REAL: el estudiante se congela en Netlify

Fecha: 2026-11-22 · App: `unimet_app` (Flutter web) · Solo frontend.

## Resumen (actualizado tras aislar la causa)

El congelamiento lo produce un **`Expanded` dentro de un `Wrap`** en el
Currículum del estudiante. En release el `as FlexParentData` lanza un
`TypeError` en **cada fotograma** y el hilo principal se colapsa
("La página no responde"). No era Realtime: con `DISABLE_REALTIME` seguía
colgándose.

El `StudentShellScreen` monta el Currículum en su `IndexedStack`, así que el
error derribaba el Panel, Retos, Currículum y Perfil a la vez. La empresa no
usa ese widget: por eso iba bien.

---

## La causa, con nombres

`lib/views/curriculum/curriculum_screen.dart`, clase `_Dato`:

```dart
Widget build(BuildContext context) {
  return Expanded(          // <-- ParentDataWidget de Flex
    child: Column(...),
  );
}
```

Y su padre:

```dart
Wrap(
  spacing: 20,
  runSpacing: 12,
  children: [
    _Dato(valor: ..., etiqueta: 'retos completados'),
    _Dato(valor: ..., etiqueta: 'empresas'),
    _Dato(valor: ..., etiqueta: 'promedio', estrella: true),
  ],
)
```

`Expanded` sólo es válido dentro de un `Flex` (Row/Column). Dentro de un `Wrap`
el `RenderObject` espera `WrapParentData`:

```
Incorrect use of ParentDataWidget.
The ParentDataWidget Expanded(flex: 1) wants to apply ParentData of type
FlexParentData to a RenderObject, which has been set up to accept ParentData of
incompatible type WrapParentData.
The offending Expanded is currently placed inside a Wrap widget.
  Column ← Expanded ← _Dato ← Wrap ← Padding ← Builder ← ...
```

- En **debug** el `assert` lo para y se ve el mensaje de arriba.
- En **release** los asserts desaparecen y el `as FlexParentData` lanza
  `TypeError: type '...' is not a subtype of type '...'` en cada frame. El
  `ErrorWidget.builder` de la app lo captura y vuelve a reconstruir, así que el
  error se repite sin parar (6.000+ líneas en la consola) y el hilo no respira.

### El commit que la introdujo

```
git log -S "child: Wrap(" -- lib/views/curriculum/curriculum_screen.dart
  40f5cce  Fase 2-3: reglas globales de layout y sin desbordes en 320 a 1280
```

`40f5cce` cambió el `Row` que contenía los `_Dato` por un `Wrap` (para no
desbordar en 320 px) y dejó el `Expanded` dentro. `_Dato` nació en `35bc1e7`.

## Por qué cuadra con todos los síntomas

- **Solo estudiante:** `_Dato` sólo existe en el Currículum del estudiante.
- **Pegado en el Panel y en "Completa tu perfil":** el shell monta las 4
  pantallas; el layout falla en el primer frame, antes de pintar.
- **Solo en Netlify/release:** en `flutter run` (debug) el assert lo delata y no
  colapsa; el build publicado es release.
- **La barra "Perfil completado" a medias:** el primer frame nunca termina, así
  que la animación de 600 ms se queda interrumpida.
- **"Reconectando…"**: era la etiqueta del sondeo de Realtime, un sintoma más;
  el Realtime no era la causa.

## Evidencia

### Antes del arreglo (build release servido en local)

Login → `#/panel`: el renderer dejaba de responder y la consola acumulaba
**6.758 líneas**, casi todas:

```
error: TypeError: Instance of 'minified:qf': type 'minified:qf' is not a subtype of type 'minified:ik'
error: Another exception was thrown: Instance of 'minified:p_<erased>'
```

Con `DISABLE_REALTIME=true` seguía colgándose (descarta Realtime).
Con `DISABLE_REALTIME=true --dart-define=DISABLE_LOGOS=true
--dart-define=DISABLE_NOTIFICACIONES=true` también.

### Reproducción con asserts (test guardián)

`test/curriculo_sin_parentdata_test.dart` monta `CurriculumScreen` con datos:
falla con el assert de parent-data antes del arreglo y pasa después.

### Después del arreglo

```
login -> /#/panel en 4 s
0 pegadas en 24 s
0 errores de tipo en consola
```

## El arreglo

`_Dato` ya no devuelve `Expanded`: devuelve un `SizedBox(width: 112)` con un
`Column(mainAxisSize: min, crossAxisAlignment: center)`. El ancho fijo mantiene
el reparto visual que daba el `Expanded` sin usar un parent-data de Flex.

## Regla para que no se repita

1. **`Expanded`/`Flexible`/`Spacer` sólo dentro de `Row`/`Column`/`Flex`.**
   Si un widget puede aparecer en un `Wrap` o en una lista, no puede llevarlos.
2. **Un widget compartido no debe asumir el tipo de su padre.** Si un `Row` se
   vuelve `Wrap` (o un `Column` en un `ListView`), hay que revisar los
   `Expanded` internos: `git log -S "Wrap("` y mirar qué hijos tiene.
3. **Cuidado con los cambios de layout "para evitar desbordes"**: son los que
   cambian un `Flex` por un `Wrap`/`ListView` y rompen el parent-data.
4. **En release los asserts no están:** un error de este tipo no salta, colapsa.
   Probar siempre en release antes de publicar.

## Lista de verificación antes de CADA despliegue

1. `flutter build web --release --dart-define=BUILD_ID=<hash>-<fecha>`
2. Servir `build/web` en local y recorrer en incógnito las pantallas de
   estudiante (3 estados) y de empresa, **en el build de release**.
3. Consola sin errores y con el sello: `RUMBO build <hash>-<fecha>`.
4. En reposo, sin peticiones en bucle.
5. Confirmar en Netlify que el despliegue nuevo está activo.
6. Verificar que lo publicado no lleva `PERF_LOG` ni otra instrumentación.

## Historial de esta investigación (por si acaso)

- `35bc1e7` creó `_Dato` con `Expanded`.
- `40f5cce` lo envolvió en un `Wrap` → **la regresión**.
- `52d7718` / `ff3bcc9` arreglaron el reintento de Realtime (no era la causa, pero
  dejó de tener tope y ahora tiene espera creciente 1,2,4...60 s).
- `84ca141` quita el `Expanded` de `_Dato` → **el arreglo de la congelación**.

## Lo que NO se pudo comprobar

- Netlify: el sitio está protegido ("This site is private"); no se hicieron
  T4–T7 ni la búsqueda por despliegues.
- Chrome de Android real: la congelación se reprodujo en Chrome de PC con el
  build de release servido en local.
- El service worker / extensiones: no se aislaron (no hacían falta: la causa era
  el código).

