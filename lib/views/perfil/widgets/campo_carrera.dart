import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/perfil_estudiante.dart';
import '../../retos/widgets/filtros_retos_bar.dart' show normalizarTexto;

/// Filtra el catálogo de carreras por [query].
///
/// Ignora mayúsculas y tildes y funciona por palabras en cualquier orden:
/// todas las palabras escritas deben aparecer en el nombre. "Otra" queda
/// siempre al final y solo si coincide con la búsqueda.
List<Carrera> filtrarCarreras(List<Carrera> opciones, String query) {
  final palabras = _palabrasBusqueda(query);
  final resultado = <Carrera>[];
  Carrera? otra;
  for (final c in opciones) {
    if (c.esOtra) {
      otra = c;
      continue;
    }
    if (_coincideCarrera(c.nombre, palabras)) resultado.add(c);
  }
  if (otra != null && _coincideCarrera(otra.nombre, palabras)) {
    resultado.add(otra);
  }
  return resultado;
}

List<String> _palabrasBusqueda(String query) {
  final n = normalizarTexto(query);
  return n.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
}

bool _coincideCarrera(String nombre, List<String> palabras) {
  if (palabras.isEmpty) return true;
  final n = normalizarTexto(nombre);
  return palabras.every((p) => n.contains(p));
}

/// Selector de carrera con búsqueda instantánea.
///
/// La lista llega de la tabla `carreras` (la agrega `PerfilRepository`) y
/// "Otra" siempre va al final. En móvil abre una hoja inferior casi a pantalla
/// completa con la caja de búsqueda arriba; en escritorio ancla la lista bajo
/// el campo y el campo es la caja de búsqueda.
///
/// La búsqueda ignora mayúsculas y tildes y funciona por palabras en cualquier
/// orden: todas las palabras escritas deben aparecer en el nombre.
class CampoCarrera extends StatefulWidget {
  const CampoCarrera({
    super.key,
    required this.valor,
    required this.opciones,
    required this.onChanged,
    this.error,
    this.hint = 'Elige tu carrera',
  });

  final Carrera? valor;
  final List<Carrera> opciones;
  final ValueChanged<Carrera> onChanged;
  final String? error;
  final String hint;

  @override
  State<CampoCarrera> createState() => _CampoCarreraState();
}

class _CampoCarreraState extends State<CampoCarrera> {
  final _busqueda = TextEditingController();
  final _foco = FocusNode();
  bool _buscando = false;

  @override
  void initState() {
    super.initState();
    _foco.addListener(_alCambiarFoco);
    _busqueda.text = widget.valor?.nombre ?? '';
  }

  @override
  void didUpdateWidget(covariant CampoCarrera oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_buscando && widget.valor != oldWidget.valor) {
      _busqueda.text = widget.valor?.nombre ?? '';
    }
  }

  @override
  void dispose() {
    _foco.removeListener(_alCambiarFoco);
    _busqueda.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _alCambiarFoco() {
    if (_foco.hasFocus && !_buscando) {
      _buscando = true;
      // Al tocar el campo con un valor elegido se limpia para escribir la
      // búsqueda desde cero: la lista muestra todas las carreras.
      if (_busqueda.text.isNotEmpty) _busqueda.clear();
    } else if (!_foco.hasFocus && _buscando) {
      _buscando = false;
      _busqueda.text = widget.valor?.nombre ?? '';
    }
  }

  /// Filtra por palabras en cualquier orden (normalizando tildes y
  /// mayúsculas). "Otra" queda al final y solo si coincide con la búsqueda.
  List<Carrera> _filtrar(String query) =>
      filtrarCarreras(widget.opciones, query);

  @override
  Widget build(BuildContext context) {
    final esMovil = MediaQuery.sizeOf(context).width < 600;
    if (esMovil) {
      return _CampoCarrera(
        hint: widget.hint,
        nombre: widget.valor?.nombre,
        error: widget.error,
        onTap: () => _abrirHoja(context),
      );
    }
    return RawAutocomplete<Carrera>(
      textEditingController: _busqueda,
      focusNode: _foco,
      optionsBuilder: (v) => _filtrar(v.text),
      displayStringForOption: (c) => c.nombre,
      optionsViewOpenDirection: OptionsViewOpenDirection.down,
      onSelected: widget.onChanged,
      fieldViewBuilder: (context, ctrl, foco, onSubmitted) => TextField(
        controller: ctrl,
        focusNode: foco,
        minLines: 1,
        maxLines: 2,
        style: const TextStyle(fontSize: 15, color: AppColors.navy900),
        decoration: InputDecoration(
          hintText: widget.hint,
          hintStyle: const TextStyle(color: AppColors.inkMuted),
          errorText: widget.error,
          filled: true,
          fillColor: AppColors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: _borde(error: widget.error != null),
          enabledBorder: _borde(error: widget.error != null),
          focusedBorder: _borde(focused: true),
          suffixIcon: const Icon(Icons.search, size: 20),
        ),
        onSubmitted: (_) => onSubmitted(),
      ),
      optionsViewBuilder: (context, onSelected, options) {
        final lista = options.toList();
        final otra = _otra;
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      '${_sinOtra(lista)} carreras',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ),
                  if (lista.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'No encontramos esa carrera. Puedes elegir '
                            '"Otra".',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.navy900,
                            ),
                          ),
                          if (otra != null)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Otra'),
                              onTap: () => onSelected(otra),
                            ),
                        ],
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        itemCount: lista.length,
                        itemBuilder: (ctx, i) => _OpcionCarrera(
                          carrera: lista[i],
                          seleccionada: lista[i] == widget.valor,
                          onTap: () => onSelected(lista[i]),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Carrera? get _otra {
    for (final c in widget.opciones) {
      if (c.esOtra) return c;
    }
    return null;
  }

  static int _sinOtra(List<Carrera> lista) =>
      lista.where((c) => !c.esOtra).length;

  Future<void> _abrirHoja(BuildContext context) async {
    final altura = MediaQuery.sizeOf(context).height * 0.92;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final seleccion = await showModalBottomSheet<Carrera>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: viewInsets),
        child: _HojaCarrera(
          opciones: widget.opciones,
          valor: widget.valor,
          altura: altura - viewInsets,
          onElegir: (c) => Navigator.pop(ctx, c),
        ),
      ),
    );
    if (seleccion != null) widget.onChanged(seleccion);
  }
}

/// Caja de selección del campo (la misma en móvil y escritorio).
class _CampoCarrera extends StatelessWidget {
  const _CampoCarrera({
    required this.hint,
    required this.nombre,
    required this.onTap,
    this.error,
  });

  final String hint;
  final String? nombre;
  final VoidCallback onTap;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: hint,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: error != null ? AppColors.error : AppColors.line,
            ),
          ),
          child: Row(children: [
            Expanded(
              child: Text(
                nombre ?? hint,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  color:
                      nombre == null ? AppColors.inkMuted : AppColors.navy900,
                ),
              ),
            ),
            const Icon(Icons.search, size: 20),
          ]),
        ),
      ),
    );
  }
}

/// Hoja inferior de búsqueda (móvil).
class _HojaCarrera extends StatefulWidget {
  const _HojaCarrera({
    required this.opciones,
    required this.valor,
    required this.altura,
    required this.onElegir,
  });

  final List<Carrera> opciones;
  final Carrera? valor;
  final double altura;
  final ValueChanged<Carrera> onElegir;

  @override
  State<_HojaCarrera> createState() => _HojaCarreraState();
}

class _HojaCarreraState extends State<_HojaCarrera> {
  final _busqueda = TextEditingController();
  final _foco = FocusNode();

  @override
  void dispose() {
    _busqueda.dispose();
    _foco.dispose();
    super.dispose();
  }

  List<Carrera> get _filtradas =>
      filtrarCarreras(widget.opciones, _busqueda.text);

  Carrera? get _otra {
    for (final c in widget.opciones) {
      if (c.esOtra) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final lista = _filtradas;
    final otra = _otra;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.altura),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _busqueda,
                focusNode: _foco,
                autofocus: true,
                style: const TextStyle(fontSize: 15, color: AppColors.navy900),
                decoration: InputDecoration(
                  hintText: 'Buscar carrera',
                  hintStyle: const TextStyle(color: AppColors.inkMuted),
                  prefixIcon: const Icon(Icons.search, size: 20),
                  filled: true,
                  fillColor: AppColors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: _borde(),
                  enabledBorder: _borde(),
                  focusedBorder: _borde(focused: true),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                '${lista.where((c) => !c.esOtra).length} carreras',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.inkMuted,
                ),
              ),
            ),
            const SizedBox(height: 4),
            if (lista.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No encontramos esa carrera. Puedes elegir "Otra".',
                      style: TextStyle(fontSize: 14, color: AppColors.navy900),
                    ),
                    if (otra != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Otra'),
                        onTap: () => widget.onElegir(otra),
                      ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: lista.length,
                  itemBuilder: (ctx, i) => _OpcionCarrera(
                    carrera: lista[i],
                    seleccionada: lista[i] == widget.valor,
                    onTap: () => widget.onElegir(lista[i]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OpcionCarrera extends StatelessWidget {
  const _OpcionCarrera({
    required this.carrera,
    required this.seleccionada,
    required this.onTap,
  });

  final Carrera carrera;
  final bool seleccionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(
        carrera.nombre,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 15, color: AppColors.navy900),
      ),
      trailing: seleccionada
          ? const Icon(Icons.check, size: 20, color: AppColors.orange)
          : null,
      onTap: onTap,
    );
  }
}

OutlineInputBorder _borde({bool focused = false, bool error = false}) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(
        color: focused
            ? AppColors.orange
            : error
                ? AppColors.error
                : AppColors.line,
        width: focused ? 1.5 : 1,
      ),
    );
