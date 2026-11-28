import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../controllers/empresa_retos_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../models/reto_empresa.dart';
import '../../../utils/fecha_es.dart';
import '../widgets/rumbo_button.dart';
import '../widgets/rumbo_card.dart';
import '../widgets/rumbo_chips.dart';
import 'widgets/reto_acciones.dart';
import '../../core/realtime/realtime_sync.dart';
import '../../core/theme/breakpoints.dart';

/// Mis retos de la empresa: `/empresa/retos`.
class EmpresaRetosScreen extends ConsumerStatefulWidget {
  const EmpresaRetosScreen({super.key});

  @override
  ConsumerState<EmpresaRetosScreen> createState() => _EmpresaRetosScreenState();
}

class _EmpresaRetosScreenState extends ConsumerState<EmpresaRetosScreen> {
  String _filtro = 'todos';

  /// Retos que acaban de eliminarse: se colapsan con animación antes de
  /// desaparecer de la lista.
  final Set<String> _eliminandose = {};

  static const _filtros = [
    'todos',
    'borrador',
    'publicado',
    'en_curso',
    'cerrado'
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // El panel enlaza aquí con `?filtro=publicado` (por ejemplo) para abrir
    // la lista filtrada. Se aplica una sola vez al llegar.
    final goRouter = GoRouter.maybeOf(context);
    if (goRouter == null) return;
    final pedido = goRouter
        .routerDelegate.currentConfiguration.uri.queryParameters['filtro'];
    if (pedido != null && _filtros.contains(pedido) && pedido != _filtro) {
      _filtro = pedido;
    }
  }

  @override
  Widget build(BuildContext context) {
    escucharRealtime(ref, (e) {
      if (esEventoDeRetos(e)) {
        ref
            .read(empresaRetosControllerProvider.notifier)
            .cargar(silenciosa: true);
      }
    });
    final state = ref.watch(empresaRetosControllerProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = Breakpoints.deAncho(width) == TipoPantalla.ancho;

    final retos = _filtrar(state.retos);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: RefreshIndicator(
        // Pull-to-refresh: si la lista se queda cargando, la empresa puede
        // recargarla sin salir de la pantalla.
        onRefresh: () =>
            ref.read(empresaRetosControllerProvider.notifier).cargar(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 32 : 20,
                  vertical: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mis retos',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final f in _filtros)
                          FilterChip(
                            // Cada chip dice cuántos retos hay en ese estado.
                            label: Text(
                                '${_etiquetaFiltro(f)} ${_conteo(f, state.retos)}'),
                            selected: _filtro == f,
                            onSelected: (_) => setState(() => _filtro = f),
                            selectedColor: AppColors.yellowSoft,
                            checkmarkColor: AppColors.navy900,
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (state.isLoading)
                      const Column(
                        children: [
                          RumboSkeletonPlaceholder(),
                          SizedBox(height: 16),
                          RumboSkeletonPlaceholder(),
                        ],
                      )
                    else if (state.errorMessage != null)
                      _ErrorBloque(
                        detalle: state.detalleError,
                        onReintentar: () => ref
                            .read(empresaRetosControllerProvider.notifier)
                            .cargar(),
                      )
                    else if (retos.isEmpty)
                      _CajaVacia(
                        texto: _filtro == 'todos'
                            ? 'Aún no has publicado retos.'
                            : 'No hay retos en este estado.',
                        icono: _filtro == 'todos'
                            ? Icons.campaign_outlined
                            : Icons.filter_alt_off_outlined,
                        boton: _filtro == 'todos'
                            ? RumboButton.primary(
                                label: 'Crear reto',
                                icon: Icons.add,
                                onPressed: () =>
                                    context.go('/empresa/retos/nuevo'),
                              )
                            : TextButton(
                                onPressed: () =>
                                    setState(() => _filtro = 'todos'),
                                child: const Text('Ver todos los retos'),
                              ),
                      )
                    else
                      for (final reto in retos)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _RetoEmpresaCard(
                            reto: reto,
                            colapsando: _eliminandose.contains(reto.id),
                            onEliminada: _alEliminarReto,
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// ¿El reto pertenece a ese filtro? Usa SIEMPRE `estadoVisible`, la única
  /// definición de estado de la app.
  bool _cumple(RetoEmpresa r, String filtro) => switch (filtro) {
        'borrador' => r.estadoVisible == EstadoVisibleReto.borrador,
        'publicado' => r.estadoVisible == EstadoVisibleReto.publicado,
        'en_curso' => r.estadoVisible == EstadoVisibleReto.enCurso,
        'cerrado' => r.estadoVisible == EstadoVisibleReto.cerrado,
        _ => true,
      };

  /// Cuántos retos hay en cada filtro (para los chips).
  int _conteo(String filtro, List<RetoEmpresa> retos) =>
      retos.where((r) => _cumple(r, filtro)).length;

  List<RetoEmpresa> _filtrar(List<RetoEmpresa> retos) =>
      retos.where((r) => _cumple(r, _filtro)).toList();

  /// La tarjeta desaparece con animación al eliminarse.
  void _alEliminarReto(String id) {
    setState(() => _eliminandose.add(id));
    Timer(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      setState(() => _eliminandose.remove(id));
    });
  }

  static String _etiquetaFiltro(String f) => switch (f) {
        'borrador' => 'Borrador',
        'publicado' => 'Publicado',
        'en_curso' => 'En curso',
        'cerrado' => 'Cerrado',
        _ => 'Todos',
      };
}

class _RetoEmpresaCard extends ConsumerWidget {
  const _RetoEmpresaCard({
    required this.reto,
    required this.colapsando,
    required this.onEliminada,
  });

  final RetoEmpresa reto;

  /// true cuando se está colapsando tras eliminarse.
  final bool colapsando;

  final ValueChanged<String> onEliminada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: colapsando
          ? const SizedBox(width: double.infinity)
          : _contenido(context, ref),
    );
  }

  Widget _contenido(BuildContext context, WidgetRef ref) {
    return RumboCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Expanded: el badge y el aviso pueden ser más anchos que la
              // tarjeta en móvil; dentro de un Wrap se pegan a la línea
              // siguiente en vez de desbordar.
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _BadgeEstado(reto: reto),
                    ..._avisosReto(reto),
                  ],
                ),
              ),
              _BotonMenuReto(reto: reto, onEliminada: onEliminada),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            reto.titulo,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.navy900,
            ),
          ),
          Text(
            reto.areaNombre,
            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
          // Fecha de creación: distingue retos con el mismo título (hay datos
          // de prueba duplicados). No se borran los datos, se muestran.
          const SizedBox(height: 4),
          Text(
            'Creado el ${FechaEs.formatoCorto(reto.creadoEn)}',
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _Metrica(icono: Icons.group, valor: reto.candidatosPendientes),
              _Metrica(icono: Icons.play_arrow, valor: reto.enCurso),
              _Metrica(icono: Icons.hourglass_bottom, valor: reto.enRevision),
              _Metrica(icono: Icons.check, valor: reto.completados),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(color: AppColors.line, height: 1),
          const SizedBox(height: 12),
          // El botón "Ver" NO puede quedar directo en un Row: recibe ancho
          // infinito y lanza "BoxConstraints forces an infinite width" en
          // performLayout, lo que deja el árbol en mal estado y la app
          // congelada. Los textos van en Expanded/Flexible.
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              BudgetBadge(
                'US\$${reto.presupuestoUsd}',
                etiqueta: 'Presupuesto',
              ),
              Text(
                'Cupos ${reto.cuposOcupados}/${reto.cupos}',
                style: const TextStyle(fontSize: 13, color: AppColors.navy900),
              ),
              Text(
                'Postulaciones hasta ${FechaEs.formatoCorto(reto.fechaLimite)}',
                style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton(
              onPressed: () => context.go('/empresa/retos/${reto.id}'),
              child: const Text('Ver'),
            ),
          ),
        ],
      ),
    );
  }

  /// Chips de situación del reto. Solo miran los contadores reales, nunca
  /// `cuposCompletos`.
  List<Widget> _avisosReto(RetoEmpresa r) {
    final chips = <Widget>[];

    // Un Cerrado con candidatos pendientes NO se oculta: se avisa.
    if (r.candidatosPendientes > 0) {
      chips.add(_ChipInfo(
        texto: '${r.candidatosPendientes} candidatos '
            '${r.estadoVisible == EstadoVisibleReto.cerrado ? 'pendientes' : 'nuevos'}',
        fondo: AppColors.orange.withValues(alpha: 0.12),
        color: AppColors.orange,
      ));
    }
    if (r.estadoVisible == EstadoVisibleReto.enCurso && r.enRevision > 0) {
      chips.add(_ChipInfo(
        texto: '${r.enRevision} entregas por revisar',
        fondo: AppColors.yellowSoft,
        color: AppColors.amberText,
      ));
    }
    if (r.completados > 0) {
      chips.add(_ChipInfo(
        texto: '${r.completados} completados',
        fondo: const Color(0xFFDCFCE7),
        color: const Color(0xFF15803D),
      ));
    }
    return chips;
  }
}

/// Botón de 3 puntos de la tarjeta.
///
/// Pide `estado_edicion_reto` ANTES de mostrar el menú: así "Cerrar" y
/// "Editar" se ocultan si el reto ya está cerrado y "Eliminar" siempre está
/// disponible (en rojo). El menú es blanco con borde fino y sombra suave.
class _BotonMenuReto extends ConsumerWidget {
  const _BotonMenuReto({required this.reto, required this.onEliminada});

  final RetoEmpresa reto;
  final ValueChanged<String> onEliminada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Builder(
      builder: (botonContext) => IconButton(
        icon: const Icon(Icons.more_vert),
        tooltip: 'Acciones del reto',
        onPressed: () => _abrir(context, ref, botonContext),
      ),
    );
  }

  Future<void> _abrir(
    BuildContext context,
    WidgetRef ref,
    BuildContext botonContext,
  ) async {
    final estado = await _pedirEstado(ref);
    if (!botonContext.mounted) return;

    final cerrado = reto.estadoVisible == EstadoVisibleReto.cerrado ||
        (estado?.cerradoOCompletado ?? false);

    const estilo = EstiloMenuReto();
    final accion = await showMenu<String>(
      context: botonContext,
      position: _posicion(botonContext),
      color: estilo.color,
      shadowColor: estilo.shadowColor,
      surfaceTintColor: estilo.surfaceTintColor,
      elevation: estilo.elevation,
      shape: estilo.shape,
      menuPadding: estilo.menuPadding,
      items: [
        if (!cerrado && (estado?.puedeEditar ?? true))
          PopupMenuItem(
            value: 'editar',
            child: Text('Editar', style: textoMenuReto()),
          ),
        if (!cerrado && (estado?.puedeCerrar ?? true))
          PopupMenuItem(
            value: 'cerrar',
            child: Text('Cerrar', style: textoMenuReto()),
          ),
        // "Eliminar" siempre se puede tocar: el servidor decide si procede.
        PopupMenuItem(
          value: 'eliminar',
          child: Text('Eliminar', style: textoMenuEliminar()),
        ),
      ],
    );

    if (accion == null || !context.mounted) return;

    switch (accion) {
      case 'editar':
        context.go('/empresa/retos/${reto.id}/editar');
      case 'cerrar':
        await cerrarRetoAccion(context, ref, reto.id);
      case 'eliminar':
        final borrada = await eliminarRetoAccion(
          context,
          ref,
          reto.id,
          postulacionesSinAceptar: reto.candidatosPendientes,
          puedeEliminarLocal: !reto.tieneActividad,
        );
        if (borrada) onEliminada(reto.id);
    }
  }

  Future<EstadoEdicionReto?> _pedirEstado(WidgetRef ref) async {
    try {
      return await ref
          .read(empresaRetosControllerProvider.notifier)
          .estadoEdicion(reto.id);
    } catch (e, st) {
      debugPrint('[mis-retos] estado_edicion_reto FALLÓ: $e\n$st');
      return null;
    }
  }

  RelativeRect _posicion(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) {
      return const RelativeRect.fromLTRB(0, 0, 0, 0);
    }
    final origen = box.localToGlobal(Offset.zero, ancestor: overlay);
    return RelativeRect.fromRect(
      Rect.fromLTWH(
        origen.dx,
        origen.dy + box.size.height,
        box.size.width,
        box.size.height,
      ),
      Offset.zero & overlay.size,
    );
  }
}

extension on RetoEmpresa {
  bool get tieneActividad =>
      candidatosPendientes > 0 ||
      enCurso > 0 ||
      enRevision > 0 ||
      completados > 0;
}

class _BadgeEstado extends StatelessWidget {
  const _BadgeEstado({required this.reto});
  final RetoEmpresa reto;

  @override
  Widget build(BuildContext context) {
    final (fondo, texto, label) = switch (reto.estadoVisible) {
      EstadoVisibleReto.borrador => (
          const Color(0xFFE5E5E5),
          AppColors.inkMuted,
          'Borrador'
        ),
      EstadoVisibleReto.publicado => (
          const Color(0xFFDCFCE7),
          const Color(0xFF15803D),
          'Publicado'
        ),
      EstadoVisibleReto.enCurso => (
          AppColors.yellowSoft,
          AppColors.amberText,
          'En curso'
        ),
      // Con completados: verde "Completado". Sin ellos: gris "Cerrado".
      EstadoVisibleReto.cerrado => reto.esCompletado
          ? (const Color(0xFFDCFCE7), const Color(0xFF15803D), 'Completado')
          : (const Color(0xFF404040), Colors.white, 'Cerrado'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: texto,
        ),
      ),
    );
  }
}

class _ChipInfo extends StatelessWidget {
  const _ChipInfo({
    required this.texto,
    required this.fondo,
    required this.color,
  });

  final String texto;
  final Color fondo;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        texto,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica({required this.icono, required this.valor});
  final IconData icono;
  final int valor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, size: 16, color: AppColors.inkMuted),
        const SizedBox(width: 4),
        Text('$valor',
            style: const TextStyle(fontSize: 13, color: AppColors.navy900)),
      ],
    );
  }
}

class RumboSkeletonPlaceholder extends StatelessWidget {
  const RumboSkeletonPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return RumboCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          _Linea(ancho: 120, alto: 16),
          SizedBox(height: 12),
          _Linea(ancho: 240, alto: 20),
          SizedBox(height: 8),
          _Linea(ancho: 160, alto: 14),
        ],
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({required this.ancho, required this.alto});
  final double ancho;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _CajaVacia extends StatelessWidget {
  const _CajaVacia({required this.texto, this.boton, this.icono});
  final String texto;
  final Widget? boton;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          if (icono != null) ...[
            Icon(icono, size: 40, color: AppColors.inkMuted),
            const SizedBox(height: 12),
          ],
          Text(
            texto,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.inkMuted),
          ),
          if (boton != null) ...[const SizedBox(height: 16), boton!],
        ],
      ),
    );
  }
}

class _ErrorBloque extends ConsumerWidget {
  const _ErrorBloque({
    required this.onReintentar,
    this.detalle,
  });
  final String? detalle;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RumboCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_outlined,
              size: 40, color: AppColors.inkMuted),
          const SizedBox(height: 12),
          Text(
            'No pudimos cargar tus retos.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy900,
            ),
          ),
          // El error real solo en debug: en release no se expone.
          if (kDebugMode && detalle != null) ...[
            const SizedBox(height: 6),
            Text(
              detalle!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.inkMuted,
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: onReintentar,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}
