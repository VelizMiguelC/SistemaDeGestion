import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../main.dart' show AppDrawer, NotitaProvider, irASeccion;
import '../models/notita_model.dart';

const Color _colorNotitas = Color(0xFFFFB800); // Amarillo post-it, igual que en el menú
const Color _colorRealizada = Color(0xFF34C759);

final _formatoFecha = DateFormat('dd/MM/yyyy');
final _formatoHora = DateFormat('HH:mm');
const _diasSemana = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

/// "jueves 16/10/2026" (sin depender de inicializar los datos de fecha en español).
String _fechaConDia(DateTime f) => '${_diasSemana[f.weekday - 1]} ${_formatoFecha.format(f)}';

/// -----------------------------------------------------------------------
/// PANTALLA: NOTITAS
/// -----------------------------------------------------------------------

class NotitasScreen extends StatefulWidget {
  const NotitasScreen({super.key});

  @override
  State<NotitasScreen> createState() => _NotitasScreenState();
}

class _NotitasScreenState extends State<NotitasScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(length: 2, vsync: this);
  late final Stream<List<NotitaModel>> _stream = context.read<NotitaProvider>().stream;
  final _busquedaCtrl = TextEditingController();

  @override
  void dispose() {
    _tabController.dispose();
    _busquedaCtrl.dispose();
    super.dispose();
  }

  bool _coincideBusqueda(NotitaModel n) {
    final q = _busquedaCtrl.text.trim().toLowerCase();
    if (q.isEmpty) return true;
    return '${n.titulo} ${n.detalle} ${n.motivo}'.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(title: const Text('Notitas')),
      body: StreamBuilder<List<NotitaModel>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error al cargar las notitas: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final todas = snapshot.data!.where(_coincideBusqueda).toList();
          final pendientes = todas.where((n) => !n.realizada).toList()..sort(compararPendientes);
          final realizadas = todas.where((n) => n.realizada).toList()..sort(compararRealizadas);

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: TextField(
                  controller: _busquedaCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Buscar en título, detalle o para qué',
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    suffixIcon: _busquedaCtrl.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(_busquedaCtrl.clear),
                          ),
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                tabs: [
                  Tab(text: 'Pendientes (${pendientes.length})'),
                  Tab(text: 'Realizadas (${realizadas.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _ListaNotitas(
                      notitas: pendientes,
                      mensajeVacio: 'No hay notitas pendientes',
                    ),
                    _ListaNotitas(
                      notitas: realizadas,
                      mensajeVacio: 'Todavía no hay notitas realizadas',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => abrirFormularioNotita(context),
        icon: const Icon(Icons.add),
        label: const Text('Nueva notita'),
      ),
    );
  }
}

/// Abre el formulario de alta/edición como modal. Público para usarlo
/// también desde el Dashboard.
void abrirFormularioNotita(BuildContext context, {NotitaModel? notita}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => NotitaFormSheet(notita: notita),
  );
}

Future<void> _marcarRealizada(BuildContext context, NotitaModel notita) async {
  final provider = context.read<NotitaProvider>();
  final messenger = ScaffoldMessenger.of(context);
  await provider.actualizar(notita.conFechaRealizada(DateTime.now()));
  messenger.showSnackBar(
    SnackBar(
      content: Text('"${notita.titulo}" realizada hoy'),
      action: SnackBarAction(
        label: 'Deshacer',
        onPressed: () => provider.actualizar(notita.conFechaRealizada(null)),
      ),
    ),
  );
}

Future<void> _eliminar(BuildContext context, NotitaModel notita) async {
  final provider = context.read<NotitaProvider>();
  final confirmar = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Eliminar notita'),
      content: Text('¿Eliminar "${notita.titulo}"? Esta acción no se puede deshacer.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton.tonal(
          style: FilledButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  if (confirmar == true) await provider.eliminar(notita.id);
}

class _ListaNotitas extends StatelessWidget {
  final List<NotitaModel> notitas;
  final String mensajeVacio;

  const _ListaNotitas({required this.notitas, required this.mensajeVacio});

  @override
  Widget build(BuildContext context) {
    if (notitas.isEmpty) return Center(child: Text(mensajeVacio));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
      itemCount: notitas.length,
      itemBuilder: (context, i) => _NotitaCard(notita: notitas[i]),
    );
  }
}

/// -----------------------------------------------------------------------
/// TARJETA DE NOTITA
/// -----------------------------------------------------------------------

class _NotitaCard extends StatelessWidget {
  final NotitaModel notita;
  const _NotitaCard({required this.notita});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorBorde = notita.realizada
        ? _colorRealizada
        : (notita.importante ? _colorNotitas : theme.colorScheme.outlineVariant);
    final provider = context.read<NotitaProvider>();

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Container(
        decoration: BoxDecoration(border: Border(left: BorderSide(color: colorBorde, width: 5))),
        child: InkWell(
          onTap: () => abrirFormularioNotita(context, notita: notita),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 4, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  tooltip: notita.importante ? 'Quitar de importantes' : 'Marcar como importante',
                  icon: Icon(
                    notita.importante ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: notita.importante ? _colorNotitas : theme.colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () =>
                      provider.actualizar(notita.copyWith(importante: !notita.importante)),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notita.titulo,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            decoration: notita.realizada ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        if (notita.detalle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(notita.detalle, style: theme.textTheme.bodyMedium),
                        ],
                        if (notita.motivo.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          _Linea(
                            icon: Icons.flag_outlined,
                            texto: 'Para qué: ${notita.motivo}',
                          ),
                        ],
                        const SizedBox(height: 6),
                        _Linea(
                          icon: Icons.edit_calendar_outlined,
                          texto: 'Anotada el ${_fechaConDia(notita.fechaCreacion)} '
                              'a las ${_formatoHora.format(notita.fechaCreacion)}',
                        ),
                        if (notita.realizada) ...[
                          const SizedBox(height: 4),
                          _Linea(
                            icon: Icons.check_circle,
                            color: _colorRealizada,
                            texto: 'Realizada el ${_fechaConDia(notita.fechaRealizada!)}',
                          ),
                        ],
                        if (!notita.realizada) ...[
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed: () => _marcarRealizada(context, notita),
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Marcar como realizada'),
                            style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_vert),
                  onSelected: (accion) {
                    if (accion == 'editar') abrirFormularioNotita(context, notita: notita);
                    if (accion == 'reabrir') provider.actualizar(notita.conFechaRealizada(null));
                    if (accion == 'eliminar') _eliminar(context, notita);
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'editar',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Editar'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    if (notita.realizada)
                      const PopupMenuItem(
                        value: 'reabrir',
                        child: ListTile(
                          leading: Icon(Icons.undo),
                          title: Text('Volver a pendiente'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    PopupMenuItem(
                      value: 'eliminar',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline, color: theme.colorScheme.error),
                        title: Text('Eliminar', style: TextStyle(color: theme.colorScheme.error)),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  final IconData icon;
  final String texto;
  final Color? color;

  const _Linea({required this.icon, required this.texto, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 14, color: c),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            texto,
            style: theme.textTheme.bodySmall?.copyWith(
              color: c,
              fontWeight: color != null ? FontWeight.w600 : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// -----------------------------------------------------------------------
/// FORMULARIO: NUEVA / EDITAR NOTITA
/// -----------------------------------------------------------------------

class NotitaFormSheet extends StatefulWidget {
  final NotitaModel? notita;
  const NotitaFormSheet({super.key, this.notita});

  @override
  State<NotitaFormSheet> createState() => _NotitaFormSheetState();
}

class _NotitaFormSheetState extends State<NotitaFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _tituloCtrl = TextEditingController(text: widget.notita?.titulo ?? '');
  late final _detalleCtrl = TextEditingController(text: widget.notita?.detalle ?? '');
  late final _motivoCtrl = TextEditingController(text: widget.notita?.motivo ?? '');
  late bool _importante = widget.notita?.importante ?? false;
  late DateTime? _fechaRealizada = widget.notita?.fechaRealizada;
  bool _guardando = false;

  bool get _esEdicion => widget.notita != null;

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _detalleCtrl.dispose();
    _motivoCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFechaRealizada() async {
    final elegida = await showDatePicker(
      context: context,
      initialDate: _fechaRealizada ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (elegida != null) setState(() => _fechaRealizada = elegida);
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);

    final notita = NotitaModel(
      id: widget.notita?.id ?? '',
      titulo: _tituloCtrl.text.trim(),
      detalle: _detalleCtrl.text.trim(),
      motivo: _motivoCtrl.text.trim(),
      importante: _importante,
      fechaCreacion: widget.notita?.fechaCreacion ?? DateTime.now(),
      fechaRealizada: _fechaRealizada,
    );

    try {
      final provider = context.read<NotitaProvider>();
      if (_esEdicion) {
        await provider.actualizar(notita);
      } else {
        await provider.agregar(notita);
      }
      if (mounted) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(content: Text(_esEdicion ? 'Notita actualizada' : 'Notita guardada')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al guardar: $e')));
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return Form(
            key: _formKey,
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Text(_esEdicion ? 'Editar notita' : 'Nueva notita', style: theme.textTheme.titleLarge),
                if (_esEdicion) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Anotada el ${_fechaConDia(widget.notita!.fechaCreacion)} '
                    'a las ${_formatoHora.format(widget.notita!.fechaCreacion)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: _tituloCtrl,
                  autofocus: !_esEdicion,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    hintText: 'Ej: Pedir funda para el iPhone 15 de Juan',
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Poné al menos un título' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _detalleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Detalle',
                    hintText: 'Todo lo que haga falta recordar',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _motivoCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: '¿Para qué la anotás?',
                    hintText: 'Ej: Lo pidió el cliente, para el viernes',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _importante,
                  onChanged: (v) => setState(() => _importante = v),
                  secondary: Icon(Icons.star_rounded,
                      color: _importante ? _colorNotitas : theme.colorScheme.onSurfaceVariant),
                  title: const Text('Importante'),
                  subtitle: const Text('Aparece primero y en el Dashboard'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _fechaRealizada != null,
                  onChanged: (v) => setState(() => _fechaRealizada = v ? DateTime.now() : null),
                  secondary: Icon(Icons.check_circle,
                      color: _fechaRealizada != null
                          ? _colorRealizada
                          : theme.colorScheme.onSurfaceVariant),
                  title: const Text('Realizada'),
                ),
                if (_fechaRealizada != null)
                  InkWell(
                    onTap: _elegirFechaRealizada,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Día en que la realizaste',
                        suffixIcon: Icon(Icons.calendar_today, size: 18),
                      ),
                      child: Text(_fechaConDia(_fechaRealizada!)),
                    ),
                  ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _guardando ? null : _guardar,
                    child: _guardando
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_esEdicion ? 'Guardar cambios' : 'Guardar notita'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// -----------------------------------------------------------------------
/// BLOQUE DEL DASHBOARD: NOTITAS IMPORTANTES
/// -----------------------------------------------------------------------

/// Muestra las notitas importantes pendientes y un acceso rápido para
/// anotar una nueva o ver todas.
class NotitasDashboardCard extends StatefulWidget {
  const NotitasDashboardCard({super.key});

  @override
  State<NotitasDashboardCard> createState() => _NotitasDashboardCardState();
}

class _NotitasDashboardCardState extends State<NotitasDashboardCard> {
  late final Stream<List<NotitaModel>> _stream = context.read<NotitaProvider>().stream;

  void _verTodas() => irASeccion(context, NotitasScreen);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<List<NotitaModel>>(
      stream: _stream,
      builder: (context, snapshot) {
        final pendientes = (snapshot.data ?? const <NotitaModel>[])
            .where((n) => !n.realizada)
            .toList()
          ..sort(compararPendientes);
        final importantes = pendientes.where((n) => n.importante).take(5).toList();

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 10, 8, 12),
          decoration: BoxDecoration(
            color: _colorNotitas.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _colorNotitas.withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.sticky_note_2_rounded, color: _colorNotitas),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Notitas · ${pendientes.length} pendiente${pendientes.length == 1 ? '' : 's'}',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(onPressed: _verTodas, child: const Text('Ver todas')),
                  IconButton.filledTonal(
                    tooltip: 'Nueva notita',
                    icon: const Icon(Icons.add),
                    onPressed: () => abrirFormularioNotita(context),
                  ),
                ],
              ),
              if (importantes.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: Text(
                    'Marcá una notita con ⭐ para tenerla a mano acá.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                )
              else
                ...importantes.map(
                  (n) => InkWell(
                    onTap: () => abrirFormularioNotita(context, notita: n),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.star_rounded, size: 16, color: _colorNotitas),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: n.titulo,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                  if (n.motivo.isNotEmpty)
                                    TextSpan(
                                      text: ' · ${n.motivo}',
                                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                                    ),
                                ],
                              ),
                              style: theme.textTheme.bodyMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
