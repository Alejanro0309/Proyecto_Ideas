import 'dart:convert';

import '../models/pregunta_reto.dart';
import '../models/reto_empresa.dart';

/// Foto de los valores del formulario de reto, en el lenguaje del servidor.
///
/// Existe para que el envío se arme en UN solo sitio y se pueda probar sin
/// widgets ni red.
class RetoFormulario {
  const RetoFormulario({
    required this.titulo,
    required this.descripcion,
    required this.areaSlug,
    required this.duracionDias,
    required this.presupuestoUsd,
    required this.fechaLimite,
    required this.cupos,
    required this.habilidades,
    required this.entregables,
    required this.preguntas,
    required this.publicar,
  });

  final String titulo;
  final String descripcion;
  final String? areaSlug;
  final int duracionDias;
  final int presupuestoUsd;
  final DateTime fechaLimite;
  final int cupos;
  final List<String> habilidades;
  final List<String> entregables;
  final List<PreguntaReto> preguntas;

  /// Solo tiene sentido al crear un reto nuevo.
  final bool publicar;
}

bool _listasIguales(List<Object?> a, List<Object?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String _fecha(DateTime f) => f.toIso8601String().split('T').first;

/// Arma el JSON que se envía a `guardar_reto`: SOLO lo editable y cambiado.
///
/// - Crear (`original == null`) o reto en BORRADOR: se envían todos los campos.
/// - Reto PUBLICADO: se envía solo lo editable y que haya cambiado
///   (descripción, fecha límite y cupos; y habilidades, entregables y
///   preguntas cuando no estén bloqueados).
/// - Con estudiante seleccionado: solo descripción, fecha límite y cupos.
///
/// Nunca se envían campos bloqueados: el servidor los conserva.
Map<String, dynamic> construirCambiosReto({
  RetoEditable? original,
  required RetoFormulario form,
  EstadoEdicionReto? estado,
}) {
  final esBorrador = original == null || original.estado == 'borrador';
  final basicosBloqueados = !esBorrador &&
      (estado?.camposBasicosBloqueados ?? original!.estado != 'borrador');
  final habilidadesBloqueadas =
      !esBorrador && (estado?.habilidadesBloqueadas ?? original!.bloqueado);
  final entregablesBloqueados =
      !esBorrador && (estado?.entregablesBloqueados ?? original!.bloqueado);
  final preguntasBloqueadas =
      !esBorrador && (estado?.preguntasBloqueadas ?? original!.bloqueado);

  final datos = <String, dynamic>{};

  // Título, área, duración y presupuesto: solo si son editables.
  if (!basicosBloqueados) {
    datos['titulo'] = form.titulo.trim();
    datos['area_slug'] = form.areaSlug;
    datos['duracion_dias'] = form.duracionDias;
    datos['presupuesto_usd'] = form.presupuestoUsd;
  }

  // Descripción, fecha límite y cupos: editables siempre; se envían solo si
  // cambiaron (en un published).
  final descripcion = form.descripcion.trim();
  if (esBorrador || descripcion != original!.descripcion.trim()) {
    datos['descripcion'] = descripcion;
  }
  if (esBorrador || _fecha(form.fechaLimite) != _fecha(original!.fechaLimite)) {
    datos['fecha_limite'] = _fecha(form.fechaLimite);
  }
  if (esBorrador || form.cupos != original.cupos) {
    datos['cupos'] = form.cupos;
  }

  final entregables = form.entregables
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  if (!habilidadesBloqueadas) {
    if (esBorrador ||
        !_listasIguales(form.habilidades, original!.habilidades)) {
      datos['habilidades'] = form.habilidades;
    }
  }
  if (!entregablesBloqueados) {
    if (esBorrador ||
        !_listasIguales(entregables, original!.entregables)) {
      datos['entregables'] = entregables;
    }
  }
  if (!preguntasBloqueadas) {
    final preguntas = [
      for (final p in form.preguntas)
        if (form.publicar || _preguntaCompleta(p))
          p.copyWith(enunciado: p.enunciado.trim()).toJson(),
    ];
    if (esBorrador ||
        // OJO: `List<Map>.equality` es por identidad; se compara en JSON.
        jsonEncode(preguntas) !=
            jsonEncode(original!.preguntas.map((p) => p.toJson()).toList())) {
      datos['preguntas'] = preguntas;
    }
  }

  return datos;
}

bool _preguntaCompleta(PreguntaReto p) {
  final enunciado = p.enunciado.trim();
  if (enunciado.length < 5 || enunciado.length > 250) return false;
  if (p.tipo == TipoPregunta.seleccionSimple) {
    final ops = p.opciones.map((o) => o.trim()).where((o) => o.isNotEmpty);
    if (ops.length < 2 || ops.length > 6) return false;
  }
  return true;
}
