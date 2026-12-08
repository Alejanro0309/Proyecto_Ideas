# CAUSA_REAL: el campo de contraseña se bloquea

Fecha: 2026-11-21 · App: `unimet_app` (Flutter web + Android) · Solo frontend.

## Resumen

Hubo **dos** causas, y la segunda es la que lo "reintrodujo":

1. **El login y el registro no usaban el campo de contraseña arreglado.**
   El arreglo original (commit `c3c2b14`) creó `PasswordField` y lo aplicó
   solo a `auth_card.dart`. `login_screen.dart` y `register_screen.dart` se
   quedaron con su **propia copia** hecha a mano: un `TextFormField` con
   `obscureText` y un `IconButton` plano cuyo `onPressed` hacía `setState` en el
   padre, sin `ExcludeFocus` y sin restaurar el foco. Al alternar `obscureText`
   el motor reconstruye el elemento de entrada (en web el `<input>` del DOM; en
   Android se reconfigura la conexión de texto) y el campo perdía el foco: la
   página respondía pero el campo ya no recibía teclas.

2. **El limitador de longitud rechazaba teclas.** `PasswordField` llevaba
   `LengthLimitingTextInputFormatter(72)`. Al escribir de más, la tecla se
   descarta en Flutter pero el teclado/ navegador ya la había aceptado; en
   Android, con el compositor (Gboard), la región de composición queda fuera
   del texto y el campo se queda "pegado" (no borra, no responde). Era la
   recomendación anterior de "máximo 72" y fue la que lo rompió.

## Evidencia

### Historial (PASO A)

```
git log -S "PasswordField"
  a8a27bc  Fase 3: _headers ...
  3a4d794  Fase 2 (B): login y registro usan el mismo PasswordField ...
  c3c2b14  se areglo los problemas de la pagina empresa   <- lo introdujo
```

- `c3c2b14` creó `password_field.dart` y tocó `auth_card.dart`; **no tocó**
  `login_screen.dart` ni `register_screen.dart`.
- `grep -rn "obscureText" lib` antes del arreglo: 3 copias propias
  (login, registro ×2) + el `PasswordField`. Solo `auth_card.dart` usaba
  `PasswordField`.
- `git log -S "LengthLimitingTextInputFormatter"` → `c3c2b14`: el limitador se
  metió con el widget y se quedó.

### Reproducción (PASO B) — Chrome PC, build release

Instrumentación temporal (solo longitudes, nunca la contraseña), comparando el
controlador de Flutter con el `<input>` real del DOM:

| Prueba | Resultado |
|---|---|
| P1: 10 chars + 10 toques al ojo + borrar | funciona (10 → 9 → 8 → 7) |
| P2: 80 chars | Flutter 72, DOM 72 (sin desincronización en PC) |
| P3: más del máximo + ojo + escribir | Flutter 72, DOM 72 |
| carrera ojo + backspace inmediato (6 rondas) | 10 → 9 siempre, sin anomalía |

**En Chrome de PC no se reprodujo el bloqueo.** El campo se comportó bien. Por
eso la causa número 2 (limitador + compositor de Android) no se puede confirmar
en PC: necesita un teclado con compositor (Gboard), que no existe en PC.

Lo que sí se confirmó en PC: el foco y el texto se conservan con 20 toques, y
el limitador truncaba a 72 (las 8 teclas de más se descartaban en silencio).

### Lo que falló la vez anterior

- El arreglo de `c3c2b14` se aplicó **en un solo sitio** (`auth_card`), y el
  login/registro seguían con su copia propia: el arreglo nunca llegó a las
  pantallas que más se usan.
- El arreglo de `3a4d794` migró login/registro a `PasswordField` **pero mantuvo
  el `LengthLimitingTextInputFormatter`**, que es el sospechoso principal del
  "pegado" en Android.

## Arreglo

- `PasswordField` es el ÚNICO campo de contraseña: login, registro y
  "Confirmar contraseña" lo usan. No queda ninguna copia propia.
- Fuera el `LengthLimitingTextInputFormatter` y el parámetro `maxLength`. La
  longitud máxima (72) se valida **al enviar** con
  `Validators.longitudMaximaContrasena` → "Máximo 72 caracteres".
- El ojo no roba el foco (`ExcludeFocus`) y al alternar se restauran foco y
  cursor en el siguiente frame y a los 60 ms.
- Antes de alternar se **limpia la región de composición** del controlador: en
  Android, si el teclado estaba componiendo (Gboard), el cambio de tipo de
  entrada la pierde y el campo deja de responder.
- La selección que se restaura se **acota al tamaño del texto** y solo se toca
  si el texto no cambió: un temporizador tardío que pisa la selección del
  usuario deja el cursor fuera de rango y también traba la entrada.
- `enableSuggestions`/`autocorrect`/`enableIMEPersonalizedLearning` en falso y
  `TextInputType.visiblePassword`.

## Causa real de esta ronda (el error en pleno tecleo)

`auth_card.dart:217` tenía:

```dart
child: Form(
  key: _formKey,
  autovalidateMode: AutovalidateMode.onUserInteraction,   // <-- AQUÍ
  child: Column( ... ),
)
```

El `Form` envuelve el campo de contraseña y está dentro de un `AnimatedSize`
(200 ms). Con `onUserInteraction`, el error "Mínimo 8 caracteres" **aparece y
desaparece en cada tecla**: al cruzar de 8 a 7, el `InputDecorator` agrega una
línea de error, la altura del campo cambia y el `AnimatedSize` anima el tamaño
de la tarjeta. Eso pasa justo cuando el ojo ya alternó `obscureText` (que
reconstruye el input y reconfigura la conexión de texto): el campo está
enfocado, redimensionándose y con la conexión recién rehecha.

### Evidencia

- Código: `auth_card.dart:217` (`onUserInteraction`) + `AnimatedSize` en la
  misma tarjeta. `grep -rn AutovalidateMode lib` solo encuentra esa.
- `flutter/lib/src/widgets/form.dart`: `FormFieldState.validate()` corre el
  validador de un campo **aunque esté deshabilitado**, y `Form._validate` además
  llama `SemanticsService.sendAnnouncement` si hay error (otro sospechoso).
- Test de altura (`test/password_bloqueo_test.dart`): mide `TextField`,
  `InputDecorator` y la posición de un texto debajo, con 9 y con 7 caracteres.
  **En un campo aislado la altura no cambió ni antes del arreglo** (76.0 en los
  dos casos): el bloqueo no se reproduce en PC. Lo que sí queda demostrado es
  que el error sale en pleno tecleo.

### Arreglo de esta ronda (S1 + S3)

- `PasswordField` recibe un `helperText` FIJO ("Mínimo 8 caracteres"; para
  "Confirmar contraseña", "Debe coincidir con la contraseña"). El helper ocupa
  **el mismo lugar** que el error: la altura ya no depende del estado de la
  validación.
- `auth_card.dart`: `autovalidateMode: AutovalidateMode.disabled`. El error ya
  no sale en cada tecla: solo al enviar (y ahí se pone rojo).
- Se mantiene el foco y el cursor al alternar el ojo (S3), el `ExcludeFocus` del
  ojito y la limpieza de la composición de Gboard.

### Pruebas que evitan que vuelva

- `test/password_bloqueo_test.dart`: la altura no cambia al cruzar los 8; y 20
  rondas de escribir 9, ojo y borrar hasta 0 (texto, cursor y foco).
- `test/password_field_test.dart`: 200 caracteres y 20 toques; 100 y 10 toques;
  el campo no rechaza teclas; validador y medidor < 5 ms.
- `test/no_limitador_contrasena_test.dart`: falla si alguien vuelve a poner un
  `LengthLimitingTextInputFormatter`.
- `test/no_error_dinamico_contrasena_test.dart`: falla si alguien vuelve a
  poner `AutovalidateMode.onUserInteraction` en el formulario de autenticación.

### Pendiente de confirmar en tu teléfono

Los pasos exactos (T1) no se reproducen en Chrome de PC. Falta probarlos en
Chrome de Android y en el APK. Si sigue, el siguiente sospechoso es el anuncio de
semántica (`Form._validate` -> `SemanticsService.sendAnnouncement`) y el
`AnimatedSize` de la tarjeta.

### Lo que NO funciona (probado)

Cambiar la `key` del `TextFormField` al alternar (para recrear la conexión de
entrada) **pierde el foco tras varios toques seguidos**: en el navegador, tras
20 toques, `document.activeElement` pasa de `INPUT` a `FLUTTER-VIEW` y el
borrado no hace nada. Se revirtió.

## Por qué "pasa en todos los dispositivos"

No es el dispositivo: es el build. La rama que publica Netlify está en
`origin/feature/frontend = 81d9f69 (14 de noviembre)`, y en ese login el campo
sigue siendo la copia vieja:

```
git show origin/feature/frontend:lib/views/screens/auth/login_screen.dart
  107:  obscureText: _obscurePassword
  114:  suffixIcon: IconButton(
  121:      setState(() => _obscurePassword = !_obscurePassword)
  apariciones de "PasswordField": 0
```

Los 48 commits con el arreglo están en local, sin desplegar. Hasta que la
versión publicada tenga el código nuevo, todos los dispositivos cargan el login
viejo y el fallo se reproduce en todos. Por eso "sigue en Netlify" no es una
regresión del código actual: es el build viejo corriendo.

Comprobación única: la consola debe decir `RUMBO build <hash>-<fecha>`. Si dice
`sin-sello` o un hash viejo, el sitio corre código anterior.

## Pruebas que evitan que vuelva

1. `test/password_field_test.dart`: 200 caracteres y 20 toques al ojo (texto,
   cursor y foco); 100 caracteres y 10 toques; el campo no rechaza teclas y
   `Validators.password` rechaza más de 72; validador y medidor < 5 ms con
   10/100/1000 caracteres.
2. `test/no_limitador_contrasena_test.dart`: **falla** si alguien vuelve a
   poner un `LengthLimitingTextInputFormatter` en `lib/`.
3. `test/no_show_snackbar_directo_test.dart` (del trabajo anterior) sigue
   prohibiendo `showSnackBar` directo.

## Regla para que no se repita

- **Un solo widget de contraseña.** Si aparece otro `TextFormField` con
  `obscureText` en las vistas, el código está mal.
- **Nunca limites la entrada de una contraseña con `inputFormatters`.**
  Limitar = rechazar teclas = desincronización con el teclado. Se valida al
  enviar.
- Cualquier arreglo de un campo compartido se aplica a **todos** los sitios que
  lo usan: antes de dar por bueno un fix, `grep -rn "obscureText" lib`.

## Pendiente de confirmar en Android

En Chrome de PC no se reproduce. Para cerrarlo en Android necesito que lo
pruebes tú (o los pasos exactos): escribir de más y pulsar el ojo, y borrar con
el campo enfocado, en Chrome Android y en el APK. Si sigue pegado, el siguiente
candidato es no alternar `obscureText` en el mismo campo (S4/S5: dos campos con
tipo estable).
