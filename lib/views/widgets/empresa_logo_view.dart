import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/logos.dart';
import '../../core/theme/app_colors.dart';

/// Logo de una empresa: imagen con `BoxFit.contain` (sin recortar).
///
/// Mientras se sabe que hay logo pero la imagen no ha llegado, muestra un
/// ESQUELETO (nunca las iniciales: así no hay parpadeo "iniciales -> logo").
/// Si la imagen falla, reintenta dos veces (2 s y 6 s) y solo entonces vuelve
/// al placeholder con las iniciales.
class EmpresaLogoView extends StatefulWidget {
  const EmpresaLogoView({
    super.key,
    required this.url,
    required this.nombreEmpresa,
    required this.tamano,
    this.contener = true,
    this.radio = 16,
    this.borde,
    this.fondoPlaceholder = AppColors.yellowSoft,
    this.textoPlaceholder = AppColors.navy900,
    this.cacheWidth,
    this.cacheHeight,
  });

  final String? url;
  final String nombreEmpresa;

  /// Lado del recuadro (px lógicos).
  final double tamano;

  /// true → `BoxFit.contain` (logos anchos/altos no se deforman ni se cortan).
  final bool contener;

  final double radio;
  final BoxBorder? borde;

  final Color fondoPlaceholder;
  final Color textoPlaceholder;

  /// Tamaño de caché (2x el tamaño en pantalla) para no descargar de más.
  final int? cacheWidth;
  final int? cacheHeight;

  @override
  State<EmpresaLogoView> createState() => _EmpresaLogoViewState();
}

class _EmpresaLogoViewState extends State<EmpresaLogoView> {
  /// Reintentos de la imagen: 0 = intento inicial, 1 = tras 2 s, 2 = tras 6 s.
  int _intento = 0;
  Timer? _temporizador;

  /// La URL que se muestra ahora. Cambia solo cuando la nueva imagen ya está
  /// precargada, para no recortar el logo anterior a mitad de camino.
  String? _urlMostrada;

  /// El fundido solo ocurre la primera vez que el logo aparece.
  bool _fadeHecho = false;
  bool _cargada = false;

  @override
  void initState() {
    super.initState();
    _urlMostrada = _urlUtil;
  }

  String? get _urlUtil {
    final u = widget.url;
    return (u == null || u.isEmpty) ? null : u;
  }

  @override
  void didUpdateWidget(covariant EmpresaLogoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nueva = _urlUtil;
    if (nueva == _urlMostrada) return;
    _temporizador?.cancel();
    if (nueva == null) {
      // Se quedó sin logo: se quita enseguida.
      if (mounted) setState(() => _urlMostrada = null);
      return;
    }
    // Precarga la nueva imagen antes de cambiar: el logo anterior se mantiene
    // en pantalla hasta que el nuevo está listo.
    final imagen = Image.network(
      nueva,
      cacheWidth: widget.cacheWidth ?? (widget.tamano * 2).round(),
      cacheHeight: widget.cacheHeight ?? (widget.tamano * 2).round(),
    );
    precacheImage(imagen.image, context).then((_) {
      if (!mounted || _urlUtil != nueva) return;
      setState(() => _urlMostrada = nueva);
    }).catchError((Object _) {
      if (!mounted || _urlUtil != nueva) return;
      setState(() => _urlMostrada = nueva);
    });
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    super.dispose();
  }

  /// Registra el fallo y deja el reintento para DESPUÉS del build.
  ///
  /// ANTES: cuando ya no quedaban reintentos llamaba a `setState` aquí, y como
  /// `errorBuilder` se ejecuta DURANTE el build, en debug lanzaba
  /// "setState() or markNeedsBuild() called during build" y en release (sin
  /// asserts) se convertía en un bucle infinito de reconstrucciones: la pestaña
  /// se quedaba pegada y Chrome sacaba "Página sin respuesta". Por eso solo
  /// pasaba en Netlify (release) y no en debug.
  void _alFallar() {
    if (_intento >= 2) {
      // Sin reintentos: el placeholder ya se ve; no hace falta repintar.
      return;
    }
    if (_temporizador?.isActive ?? false) return; // un solo reintento a la vez
    final espera =
        _intento == 0 ? const Duration(seconds: 2) : const Duration(seconds: 6);
    _intento++;
    _temporizador = Timer(espera, () {
      if (!mounted) return;
      // Cambiar la Key reinicia el Image y reintenta la descarga.
      setState(() {});
    });
  }

  String get _iniciales => inicialesEmpresa(widget.nombreEmpresa);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Logo de ${widget.nombreEmpresa}',
      image: true,
      child: SizedBox(
        width: widget.tamano,
        height: widget.tamano,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.radio),
          child: _contenido(),
        ),
      ),
    );
  }

  Widget _contenido() {
    final urlLogo = _urlMostrada;
    if (urlLogo == null) return _placeholder();

    return AnimatedOpacity(
      opacity: _cargada || _fadeHecho ? 1 : 0,
      duration: const Duration(milliseconds: 250),
      child: Image.network(
        urlLogo,
        // La Key hace que cada reintento empiece de cero.
        key: ValueKey('img-$urlLogo-$_intento'),
        fit: widget.contener ? BoxFit.contain : BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        cacheWidth: widget.cacheWidth ?? (widget.tamano * 2).round(),
        cacheHeight: widget.cacheHeight ?? (widget.tamano * 2).round(),
        errorBuilder: (_, Object error, StackTrace? st) {
          _alFallar();
          // Tras los dos reintentos, se muestra el placeholder con iniciales.
          return _intento >= 2 ? _placeholder() : _esqueleto();
        },
        loadingBuilder: (context, child, progreso) {
          if (progreso == null) {
            if (!_cargada) {
              _cargada = true;
              _fadeHecho = true;
              // Hace falta un repintado para que el fundido se aplique: el
              // opacity se calculó en este mismo frame.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() {});
              });
            }
            return child;
          }
          // Mientras se sabe que hay logo: esqueleto, no iniciales.
          return _esqueleto();
        },
      ),
    );
  }

  Widget _esqueleto() => const _EsqueletoLogo();

  Widget _placeholder() {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: widget.fondoPlaceholder,
        borderRadius: BorderRadius.circular(widget.radio),
        border: widget.borde,
      ),
      child: Center(
        child: _iniciales.isEmpty
            ? Icon(
                Icons.business_outlined,
                size: widget.tamano * 0.45,
                color: widget.textoPlaceholder,
              )
            : FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: EdgeInsets.all(widget.tamano * 0.12),
                  child: Text(
                    _iniciales,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: widget.tamano * 0.38,
                      fontWeight: FontWeight.w800,
                      color: widget.textoPlaceholder,
                      height: 1,
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Esqueleto gris claro con un brillo que recorre el recuadro.
class _EsqueletoLogo extends StatefulWidget {
  const _EsqueletoLogo();

  @override
  State<_EsqueletoLogo> createState() => _EsqueletoLogoState();
}

class _EsqueletoLogoState extends State<_EsqueletoLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, _) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: const [
              Color(0xFFEDEDF0),
              Color(0xFFF9F9FB),
              Color(0xFFEDEDF0),
            ],
            stops: const [0.0, 0.5, 1.0],
            // El brillo recorre el recuadro de arriba-izquierda a abajo-derecha.
            transform: _GiroGradiente(_controlador.value),
          ),
        ),
      ),
    );
  }
}

/// Desplaza el degradado del esqueleto para el efecto de brillo.
class _GiroGradiente extends GradientTransform {
  const _GiroGradiente(this.porcentaje);

  final double porcentaje;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.identity()..translate(bounds.width * porcentaje - bounds.width / 2);
}
