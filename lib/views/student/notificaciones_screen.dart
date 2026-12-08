import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/breakpoints.dart';
import '../data/sample_data.dart';
import '../models/rumbo_models.dart';
import '../widgets/rumbo_card.dart';
import '../../core/realtime/realtime_sync.dart';
import '../../core/perf/perf_log.dart';

/// Todas las notificaciones del estudiante: `/notificaciones`.
///
/// La más reciente primero, con filtro por tipo, punto naranja si no está leída
/// y "Marcar todas como leídas".
///
/// TODO(backend): el sistema real de notificaciones (tabla + rpc) está
/// pendiente. Hoy el proveedor devuelve datos de ejemplo SOLO en modo debug y
/// vacío en producción: no se inventa nada.
class NotificacionesScreen extends ConsumerStatefulWidget {
  const NotificacionesScreen({super.key});

  @override
  ConsumerState<NotificacionesScreen> createState() =>
      _NotificacionesScreenState();
}

class _NotificacionesScreenState extends ConsumerState<NotificacionesScreen> {
  TipoNotificacion? _filtro;

  /// Ids marcados como leídos en esta sesión (la cuenta real llegará del
  /// servidor).
  final Set<String> _leidas = {};

  @override
  Widget build(BuildContext context) {
    PerfLog.tick('build.Notificaciones');
    // Realtime: si ya existe la conexión, se actualiza sola sin spinner.
    escucharRealtime(ref, (e) {
      if (esEventoDeRetos(e) || esEventoDeLogro(e)) {
        ref.invalidate(notificacionesProvider);
      }
    });

    final async = ref.watch(notificacionesProvider);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = Breakpoints.deAncho(width) == TipoPantalla.ancho;

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: isDesktop ? 32 : 20,
                  vertical: 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: TextButton.icon(
                            // Tras un F5 o un enlace directo no hay pila: `pop`
                            // no haría nada y "Volver" quedaría muerto.
                            onPressed: () {
                              if (context.canPop()) {
                                context.pop();
                              } else {
                                context.go('/panel');
                              }
                            },
                            icon: const Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                            ),
                            label: const Text('Volver'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Notificaciones',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    async.when(
                      loading: () => _EsqueletoListado(),
                      error: (_, __) => _ErrorBloque(
                        onReintentar: () =>
                            ref.invalidate(notificacionesProvider),
                      ),
                      data: (notificaciones) => _listado(notificaciones),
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

  Widget _listado(List<Notificacion> notificaciones) {
    if (notificaciones.isEmpty) {
      return const _CajaVacia(
        titulo: 'No tienes notificaciones por ahora.',
        subtitulo: 'Pronto verás aquí lo que pase con tus retos.',
      );
    }

    final ordenadas = [...notificaciones]
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    final filtradas = _filtro == null
        ? ordenadas
        : ordenadas.where((n) => n.tipo == _filtro).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in const [
              (null, 'Todas'),
              (TipoNotificacion.retosNuevos, 'Retos nuevos'),
              (TipoNotificacion.misRetos, 'Mis retos'),
              (TipoNotificacion.logros, 'Logros'),
            ])
              FilterChip(
                label: Text(f.$2),
                selected: _filtro == f.$1,
                onSelected: (_) => setState(() => _filtro = f.$1),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (filtradas.isEmpty)
          const _CajaVacia(
            titulo: 'No hay notificaciones en este filtro.',
            subtitulo: 'Pronto verás aquí lo que pase con tus retos.',
          )
        else ...[
          if (_filtro == TipoNotificacion.retosNuevos)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => context.go('/retos'),
                  icon: const Icon(Icons.search, size: 18),
                  label: const Text('Ver todos los retos'),
                ),
              ),
            ),
          for (final n in filtradas)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _NotificacionTile(
                notificacion: n,
                leida: n.leida || _leidas.contains(n.id),
                onTap: () => _alTocar(n),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            // TODO(backend): marcar como leídas en el servidor.
            onPressed: () => setState(() => _leidas.addAll(
                  notificaciones.map((n) => n.id),
                )),
            icon: const Icon(Icons.done_all, size: 18),
            label: const Text('Marcar todas como leídas'),
          ),
        ),
      ],
    );
  }

  void _alTocar(Notificacion n) {
    setState(() => _leidas.add(n.id));
    switch (n.tipo) {
      case TipoNotificacion.retosNuevos:
        context.go(n.retoId != null ? '/retos/${n.retoId}' : '/retos');
      case TipoNotificacion.misRetos:
        context.go(n.retoId != null ? '/retos/${n.retoId}' : '/panel');
      case TipoNotificacion.logros:
        context.go('/curriculum');
    }
  }
}

class _NotificacionTile extends StatelessWidget {
  const _NotificacionTile({
    required this.notificacion,
    required this.leida,
    required this.onTap,
  });

  final Notificacion notificacion;
  final bool leida;
  final VoidCallback onTap;

  static const _iconos = <TipoNotificacion, IconData>{
    TipoNotificacion.retosNuevos: Icons.campaign_outlined,
    TipoNotificacion.misRetos: Icons.emoji_events_outlined,
    TipoNotificacion.logros: Icons.workspace_premium_outlined,
  };

  static const _colores = <TipoNotificacion, Color>{
    TipoNotificacion.retosNuevos: Color(0xFF15803D),
    TipoNotificacion.misRetos: Color(0xFF1E40AF),
    TipoNotificacion.logros: Color(0xFFB45309),
  };

  String get _tiempo {
    final diff = DateTime.now().difference(notificacion.fecha);
    if (diff.inMinutes < 1) return 'Ahora';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
    return 'Hace ${diff.inDays} d';
  }

  @override
  Widget build(BuildContext context) {
    final color = _colores[notificacion.tipo] ?? AppColors.navy900;
    return RumboCard(
      padding: const EdgeInsets.all(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(_iconos[notificacion.tipo], size: 18, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          notificacion.titulo,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: leida ? FontWeight.w600 : FontWeight.w800,
                            color: AppColors.navy900,
                          ),
                        ),
                      ),
                      if (!leida)
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            color: AppColors.orange,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    notificacion.cuerpo,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _tiempo,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CajaVacia extends StatelessWidget {
  const _CajaVacia({required this.titulo, required this.subtitulo});

  final String titulo;
  final String subtitulo;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.notifications_off_outlined,
            size: 40,
            color: AppColors.inkMuted,
          ),
          const SizedBox(height: 12),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.navy900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitulo,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _ErrorBloque extends StatelessWidget {
  const _ErrorBloque({required this.onReintentar});
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 40,
            color: AppColors.inkMuted,
          ),
          const SizedBox(height: 12),
          const Text(
            'No pudimos cargar tus notificaciones.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.navy900,
            ),
          ),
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

/// Esqueleto de carga.
class _EsqueletoListado extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        _Linea(ancho: double.infinity, alto: 18),
        SizedBox(height: 16),
        _Linea(ancho: double.infinity, alto: 84),
        SizedBox(height: 12),
        _Linea(ancho: double.infinity, alto: 84),
      ],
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
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }
}
