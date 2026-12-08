import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../config/router/app_router.dart';
import '../config/router/router_contexto.dart';
import '../controllers/perfil_estudiante_controller.dart';
import '../controllers/providers.dart';
import '../controllers/scanner_controller.dart';
import '../models/carnet_data.dart';
import '../utils/carnet_parser.dart';
import 'widgets/app_snack.dart';
import 'widgets/cerrar_sesion.dart';

class CarnetScanScreen extends ConsumerStatefulWidget {
  const CarnetScanScreen({super.key});

  @override
  ConsumerState<CarnetScanScreen> createState() => _CarnetScanScreenState();
}

class _CarnetScanScreenState extends ConsumerState<CarnetScanScreen> {
  CameraController? _camera;
  String? _cameraError;
  String? _formError;

  Timer? _reinicioTimer;
  Timer? _esperaTimer;
  bool _reiniciando = false;
  bool _saliendo = false;
  int _fallosConsecutivos = 0;
  static const int _maxFallos = 3;

  final _cedulaCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initCamera();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(scannerControllerProvider.notifier).reset();
    });
  }

  /// Crea e inicia la cámara. Devuelve true si quedó lista.
  Future<bool> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (_saliendo || !mounted || cameras.isEmpty) return false;
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final ctrl =
          CameraController(back, ResolutionPreset.high, enableAudio: false);
      await ctrl.initialize();
      if (!mounted || _saliendo) {
        await ctrl.dispose();
        return false;
      }
      setState(() {
        _camera = ctrl;
        _cameraError = null;
      });
      return true;
    } catch (_) {
      if (!mounted || _saliendo) return false;
      setState(() => _cameraError =
          'No se pudo abrir la cámara. Revisa que hayas dado el permiso.');
      return false;
    }
  }

  /// Detiene la cámara y libera el controlador/stream.
  Future<void> _detenerCamara() async {
    final cam = _camera;
    _camera = null;
    if (cam == null) return;
    try {
      if (cam.value.isStreamingImages) await cam.stopImageStream();
    } catch (_) {}
    try {
      await cam.dispose();
    } catch (_) {}
  }

  /// Reinicio INTERNO del escáner: nunca recarga la página.
  Future<void> reiniciarEscaner() async {
    if (_reiniciando || _saliendo || !mounted) return;
    _reiniciando = true;
    _reinicioTimer?.cancel();
    _esperaTimer?.cancel();
    await _detenerCamara();
    // Limpia el frame anterior y el resultado del último intento.
    ref.read(scannerControllerProvider.notifier).reset();
    if (!mounted || _saliendo) {
      _reiniciando = false;
      return;
    }
    setState(() {});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted || _saliendo) {
      _reiniciando = false;
      return;
    }
    await _initCamera();
    if (mounted) setState(() => _reiniciando = false);
  }

  /// Sale del escáner apagando primero la cámara y cancelando todo.
  Future<void> _salir() async {
    if (_saliendo) return;
    _saliendo = true;
    _reinicioTimer?.cancel();
    _esperaTimer?.cancel();
    await _detenerCamara();
    if (!mounted) return;
    bool hayAtras = false;
    try {
      hayAtras = context.canPop();
    } catch (_) {}
    if (hayAtras) {
      context.pop();
    } else {
      // No hay pantalla anterior: principal del estudiante.
      context.go(AppRoutes.panel);
    }
  }

  Future<void> _applyFlash(bool on) async {
    try {
      await _camera?.setFlashMode(on ? FlashMode.torch : FlashMode.off);
    } catch (_) {}
  }

  Future<void> _scan() async {
    final cam = _camera;
    if (cam == null || cam.value.isTakingPicture) return;
    final controller = ref.read(scannerControllerProvider.notifier);
    try {
      final file = await cam.takePicture();
      final bytes = await file.readAsBytes();
      await controller.scanImage(file.path, bytes: bytes);
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'No se pudo tomar la foto: $e');
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    try {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await ref
          .read(scannerControllerProvider.notifier)
          .scanImage(file.path, bytes: bytes);
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Error al seleccionar imagen: $e');
    }
  }

  Future<void> _confirm() async {
    final cedula = CarnetParser.digitsOnly(_cedulaCtrl.text);
    final name = _nameCtrl.text.trim();

    if (!CarnetParser.isValidCedula(cedula)) {
      setState(() => _formError = 'La cédula no es válida. Corrígela.');
      return;
    }
    if (name.length < 3) {
      setState(() => _formError = 'Escribe tu nombre.');
      return;
    }
    setState(() => _formError = null);

    final result =
        await ref.read(scannerControllerProvider.notifier).confirmData(
              CarnetData(cedula: cedula, name: name),
            );
    if (!mounted) return;
    if (result.isSuccess) {
      AppSnack.exito(context, result.message);
      // El carnet se guardó: se invalida el perfil y el ROUTER decide a dónde
      // va (ahora, a "Completa tu perfil"). No navegamos a mano.
      ref.invalidate(perfilEstudianteProvider);
      ref.invalidate(studentProfileProvider);
      routerRefresh.ping();
      if (!mounted) return;
      context.go(AppRoutes.panel);
    }
  }

  @override
  void dispose() {
    _saliendo = true;
    _reinicioTimer?.cancel();
    _esperaTimer?.cancel();
    _detenerCamara();
    _cedulaCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ScannerState>(scannerControllerProvider, (prev, next) {
      final data = next.scannedData;
      if (data != null && prev?.scannedData != data) {
        // Un carnet leído bien reinicia el contador de fallos.
        _fallosConsecutivos = 0;
        _reinicioTimer?.cancel();
        _cedulaCtrl.text = data.formattedCedula;
        _nameCtrl.text = data.name ?? '';
        _formError = null;
      }
      if (prev?.isFlashOn != next.isFlashOn) _applyFlash(next.isFlashOn);

      // Nuevo error al leer: deja el mensaje 1.2 s y reinicia el visor.
      if (next.errorMessage != null &&
          prev?.errorMessage == null &&
          next.scannedData == null) {
        _fallosConsecutivos++;
        _reinicioTimer?.cancel();
        if (_fallosConsecutivos < _maxFallos) {
          _reinicioTimer = Timer(const Duration(milliseconds: 1200), () {
            if (!mounted || _saliendo) return;
            reiniciarEscaner();
          });
        } else {
          // Tres fallos: NO se reinicia solo; se ofrece "Reintentar".
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() {});
          });
        }
      }
    });

    final state = ref.watch(scannerControllerProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || _saliendo) return;
        _salir();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Verificar carnet'),
          actions: [
            if (state.scannedData == null)
              IconButton(
                tooltip: 'Linterna',
                icon: Icon(state.isFlashOn ? Icons.flash_on : Icons.flash_off),
                onPressed: () =>
                    ref.read(scannerControllerProvider.notifier).toggleFlash(),
              ),
          ],
        ),
        body: SafeArea(
          child: state.scannedData == null ? _viewfinder(state) : _form(state),
        ),
      ),
    );
  }

  Widget _viewfinder(ScannerState state) {
    final cam = _camera;
    if (cam == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_cameraError != null)
                Text(_cameraError!, textAlign: TextAlign.center)
              else if (!_reiniciando)
                const CircularProgressIndicator(),
              if (_cameraError != null)
                TextButton.icon(
                  onPressed: _reiniciando ? null : reiniciarEscaner,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Reintentar'),
                ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Center(
                child: AspectRatio(
                  aspectRatio: 1 / cam.value.aspectRatio,
                  child: CameraPreview(cam),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: AspectRatio(
                  aspectRatio: 1.586, // proporción de un carnet
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              // Flecha atrás sobre la cámara, con círculo semitransparente.
              Positioned(
                top: 12,
                left: 12,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    tooltip: 'Volver',
                    constraints: const BoxConstraints.tightFor(
                        width: 48, height: 48),
                    onPressed: _salir,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (state.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    children: [
                      Text(
                        state.errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error),
                      ),
                      if (_fallosConsecutivos >= _maxFallos)
                        TextButton.icon(
                          onPressed: _reiniciando ? null : reiniciarEscaner,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Reintentar'),
                        ),
                    ],
                  ),
                ),
              const Text(
                  'Coloca el carnet dentro del marco, plano y con buena luz.'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: state.isScanning ? null : _scan,
                  icon: state.isScanning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.document_scanner),
                  label: Text(state.isScanning
                      ? 'Leyendo carnet (OCR)...'
                      : 'Escanear carnet'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: state.isScanning ? null : _pickImage,
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Subir foto desde galería'),
                ),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => cerrarSesion(context, ref),
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _form(ScannerState state) {
    final error = _formError ?? state.errorMessage;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text('Confirma tus datos',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Si algo se leyó mal, corrígelo antes de guardar.'),
        const SizedBox(height: 20),
        TextField(
          controller: _cedulaCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
              labelText: 'Cédula', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Nombre', border: OutlineInputBorder()),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(error,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: state.isVerifying ? null : _confirm,
          child:
              Text(state.isVerifying ? 'Guardando...' : 'Confirmar y guardar'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () =>
              ref.read(scannerControllerProvider.notifier).clearScan(),
          child: const Text('Volver a escanear'),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () => cerrarSesion(context, ref),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}
