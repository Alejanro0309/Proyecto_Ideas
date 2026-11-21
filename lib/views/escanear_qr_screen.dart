import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/realtime/realtime_sync.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/qr_rumbo.dart';
import '../../../core/perf/perf_log.dart';
import '../../../controllers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Escáner de QR del currículum. Misma pantalla para la empresa
/// (`/empresa/escanear`) y para el estudiante (`/escanear`).
///
/// Reglas que evitan los cuelgues:
/// - La cámara se abre UNA sola vez, por llamada, con timeout de 10 s y con un
///   tope de 3 reintentos. El widget `MobileScanner` lleva `autoStart: false`
///   para que no abra la cámara por su cuenta además de la nuestra.
/// - Ningún callback de error reabre la cámara: los reintentos los pide siempre
///   el usuario o el retorno a primer plano.
/// - Al conceder el permiso, Android saca la app de `resumed`; al volver se
///   reintenta solo una vez y la cámara arranca sin refrescar.
/// - La cámara se suelta al salir de la pantalla y al pasar a segundo plano.
class EscanearQrScreen extends ConsumerStatefulWidget {
  const EscanearQrScreen({super.key});

  @override
  ConsumerState<EscanearQrScreen> createState() => _EscanearQrScreenState();
}

/// Máximo de veces que se intenta abrir la cámara sin que el usuario toque
/// "Reintentar".
const int kMaxReintentosCamara = 3;

/// Límite de espera para abrir la cámara.
const Duration kTimeoutCamara = Duration(seconds: 10);

enum _EstadoCamara {
  iniciando,
  listo,
  permisoDenegado,
  sinCamara,
  tiempoAgotado,
  error,
}

class _EscanearQrScreenState extends ConsumerState<EscanearQrScreen>
    with WidgetsBindingObserver {
  MobileScannerController? _controller;

  _EstadoCamara _estado = _EstadoCamara.iniciando;
  bool _procesando = false;

  /// Aviso breve (por ejemplo "Este QR no es de RUMBO").
  String? _mensaje;

  int _reintentos = 0;
  Timer? _mensajeTimer;

  /// Referencia guardada para poder quitar la pausa del Realtime en dispose
  /// (no se puede usar `ref` después de desechar el widget).
  RealtimeController? _realtime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _realtime = ref.read(realtimeControllerProvider.notifier);
    // Un solo controlador, creado una sola vez.
    _controller = MobileScannerController(
      autoStart: false, // el widget NO arranca solo
      formats: const [BarcodeFormat.qrCode],
      detectionSpeed: DetectionSpeed.noDuplicates,
      detectionTimeoutMs: 200,
      returnImage: false,
    );
    _arrancarCamara();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mensajeTimer?.cancel();
    _mensajeTimer = null;
    // La cámara no debe quedar prendida al salir.
    final controller = _controller;
    _controller = null;
    unawaited(controller?.stop());
    unawaited(controller?.dispose());
    _realtime?.reanudar();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null) return;

    if (state == AppLifecycleState.resumed) {
      // Volvió del diálogo de permiso o de ajustes: UN solo reintento.
      if ((_estado == _EstadoCamara.permisoDenegado ||
              _estado == _EstadoCamara.tiempoAgotado ||
              _estado == _EstadoCamara.error ||
              _estado == _EstadoCamara.sinCamara) &&
          _reintentos < kMaxReintentosCamara) {
        _reintentos++;
        _arrancarCamara();
      }
      return;
    }

    // Segundo plano: suelta la cámara. Con `inactive` NO se toca, porque el
    // diálogo de permiso de Android pasa por ahí y pararía el arranque.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(controller.stop());
    }
  }

  _EstadoCamara _estadoDeError(MobileScannerErrorCode? code) => switch (code) {
        MobileScannerErrorCode.permissionDenied =>
          _EstadoCamara.permisoDenegado,
        MobileScannerErrorCode.unsupported => _EstadoCamara.sinCamara,
        _ => _EstadoCamara.error,
      };

  /// Abre la cámara. Nunca se llama desde build() ni desde un callback de error.
  Future<void> _arrancarCamara() async {
    final controller = _controller;
    if (controller == null || _procesando) return;

    _procesando = true;
    setState(() => _estado = _EstadoCamara.iniciando);
    _realtime?.pausar();

    try {
      await controller.start().timeout(kTimeoutCamara);
      if (!mounted) return;
      // El arranque puede "terminar" y a la vez dejar un error en el
      // controlador (por ejemplo, sin cámara real): se refleja en el estado.
      final err = controller.value.error;
      if (err != null) {
        setState(() => _estado = _estadoDeError(err.errorCode));
        return;
      }
      setState(() => _estado = _EstadoCamara.listo);
    } on TimeoutException {
      debugPrint(
          '[escanear-qr] la cámara no respondió en ${kTimeoutCamara.inSeconds} s');
      if (!mounted) return;
      await controller.stop().catchError((_) {});
      setState(() => _estado = _EstadoCamara.tiempoAgotado);
    } catch (e) {
      debugPrint('[escanear-qr] no se pudo abrir la cámara: $e');
      if (!mounted) return;
      final code = e is MobileScannerException ? e.errorCode : null;
      setState(() => _estado = _estadoDeError(code));
    } finally {
      _procesando = false;
    }
  }

  void _alDetectar(BarcodeCapture capture) {
    if (_procesando) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null || raw.isEmpty) return;
    _manejar(raw);
  }

  Future<void> _manejar(String raw) async {
    // 1) ¿Es un enlace de currículum de RUMBO?
    final token = QrRumbo.tokenDeCurriculo(raw);
    if (token != null) {
      _procesando = true;
      await _controller?.stop();
      if (!mounted) return;
      await context.push('/cv/$token');
      // Volvió: reanudar para seguir escaneando.
      await _controller?.start().catchError((_) {});
      _procesando = false;
      return;
    }

    // 2) ¿Es un código de logro RB-...?
    final codigo = QrRumbo.codigoDeLogro(raw);
    if (codigo != null) {
      _procesando = true;
      await _controller?.stop();
      if (!mounted) return;
      await context.push('/verificar/$codigo');
      await _controller?.start().catchError((_) {});
      _procesando = false;
      return;
    }

    // 3) No es de RUMBO: avisar y SEGUIR escaneando (no se abre nada).
    setState(() => _mensaje = 'Este QR no es de RUMBO');
    _mensajeTimer?.cancel();
    _mensajeTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _mensaje = null);
    });
  }

  Future<void> _pegarEnlace() async {
    final controlador = TextEditingController();
    final texto = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Pegar enlace o código'),
        content: TextField(
          controller: controlador,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            hintText: 'https://…/#/cv/… o RB-XXXXXXXXXXXX',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, controlador.text),
            child: const Text('Abrir'),
          ),
        ],
      ),
    );
    if (texto == null || texto.trim().isEmpty) return;
    await _manejar(texto);
  }

  @override
  Widget build(BuildContext context) {
    PerfLog.tick('build.EscanearQr');
    return Scaffold(
      backgroundColor: AppColors.navy900,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.white),
        title: const Text(
          'Escanear QR',
          style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _cuerpo()),
          _panelInferior(),
        ],
      ),
    );
  }

  Widget _cuerpo() {
    switch (_estado) {
      case _EstadoCamara.iniciando:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.white),
              SizedBox(height: 16),
              Text(
                'Activando cámara…',
                style: TextStyle(color: AppColors.white, fontSize: 14),
              ),
            ],
          ),
        );
      case _EstadoCamara.listo:
        return Stack(
          children: [
            MobileScanner(
              controller: _controller,
              onDetect: _alDetectar,
              errorBuilder: (context, error, child) => _MensajeCentrado(
                icono: Icons.no_photography_outlined,
                texto: 'No pudimos abrir la cámara. Revisa el permiso.',
              ),
            ),
            // Marco visual. En web `scanWindow` no funciona: es decoración.
            LayoutBuilder(
              builder: (context, c) {
                final lado = c.maxHeight.isFinite
                    ? c.maxHeight.clamp(120.0, 260.0)
                    : 260.0;
                return Center(
                  child: Container(
                    width: lado,
                    height: lado,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.orange, width: 3),
                    ),
                  ),
                );
              },
            ),
          ],
        );
      case _EstadoCamara.permisoDenegado:
        return _MensajeCentrado(
          icono: Icons.no_photography_outlined,
          texto: 'Necesitamos la cámara para escanear. Concede el permiso y '
              'volveremos a intentarlo solo.',
        );
      case _EstadoCamara.sinCamara:
        return const _MensajeCentrado(
          icono: Icons.no_photography_outlined,
          texto: 'Este dispositivo no tiene cámara disponible.',
        );
      case _EstadoCamara.tiempoAgotado:
        return const _MensajeCentrado(
          icono: Icons.timer_off_outlined,
          texto: 'La cámara tardó demasiado en responder. Inténtalo de nuevo.',
        );
      case _EstadoCamara.error:
        return const _MensajeCentrado(
          icono: Icons.error_outline,
          texto: 'No pudimos abrir la cámara. Revisa el permiso.',
        );
    }
  }

  Widget _panelInferior() {
    final esError =
        _estado != _EstadoCamara.listo && _estado != _EstadoCamara.iniciando;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      color: AppColors.navy800,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_estado == _EstadoCamara.listo)
            const Text(
              'Apunta al QR del currículum de un estudiante',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFFCBD5E1), fontSize: 13),
            ),
          if (_mensaje != null) ...[
            const SizedBox(height: 8),
            Text(
              _mensaje!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.orange,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (esError) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _reintentos >= kMaxReintentosCamara
                  ? null
                  : () {
                      _reintentos++;
                      _arrancarCamara();
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.orange,
                foregroundColor: AppColors.white,
                minimumSize: const Size.fromHeight(48),
              ),
              child: Text(
                _reintentos >= kMaxReintentosCamara
                    ? 'Sin reintentos automáticos'
                    : 'Activar cámara',
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pegarEnlace,
            icon: const Icon(Icons.content_paste_outlined, size: 18),
            label: const Text('Pegar enlace o código'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.white,
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: Color(0xFF475569)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MensajeCentrado extends StatelessWidget {
  const _MensajeCentrado({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48, color: AppColors.white),
            const SizedBox(height: 16),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.white, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
