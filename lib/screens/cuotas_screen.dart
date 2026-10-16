import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../main.dart' show AppDrawer;
import '../services/cuotas_calculator.dart';

final _formatoMoneda = NumberFormat.currency(locale: 'es_AR', symbol: '\$', decimalDigits: 0);

/// Documento único con los porcentajes de recargo configurados para cada
/// cantidad de cuotas -son un dato que decide Miguel, no algo que se pueda
/// derivar de ninguna API (a diferencia del dólar blue)-.
final _configCuotasRef = FirebaseFirestore.instance.collection('configuracion').doc('cuotas');

/// -----------------------------------------------------------------------
/// PANTALLA: CALCULADORA DE CUOTAS
/// -----------------------------------------------------------------------

class CuotasScreen extends StatefulWidget {
  const CuotasScreen({super.key});

  @override
  State<CuotasScreen> createState() => _CuotasScreenState();
}

class _CuotasScreenState extends State<CuotasScreen> {
  final _montoCtrl = TextEditingController();
  final _anticipoCtrl = TextEditingController();

  @override
  void dispose() {
    _montoCtrl.dispose();
    _anticipoCtrl.dispose();
    super.dispose();
  }

  Future<void> _editarPorcentajes(Map<int, double> actuales) async {
    final resultado = await showDialog<Map<String, double>>(
      context: context,
      builder: (context) => _EditarPorcentajesDialog(actuales: actuales),
    );
    if (resultado != null) {
      await _configCuotasRef.set(resultado, SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Porcentajes guardados')),
        );
      }
    }
  }

  Future<void> _copiar(String texto) async {
    await Clipboard.setData(ClipboardData(text: texto));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copiado al portapapeles')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(title: const Text('Calculadora de Cuotas')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _configCuotasRef.snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data?.data() ?? const <String, dynamic>{};
          final porcentajes = <int, double>{
            for (final n in kCuotasDisponibles) n: (data['porcentaje$n'] as num?)?.toDouble() ?? 0,
          };

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Porcentajes configurados',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _editarPorcentajes(porcentajes),
                      icon: const Icon(Icons.tune, size: 18),
                      label: const Text('Configurar'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: kCuotasDisponibles
                      .map(
                        (n) => Chip(
                          label: Text('$n cuotas: +${porcentajes[n]!.toStringAsFixed(1)}%'),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _montoCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Precio de contado',
                    prefixText: '\$ ',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _anticipoCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Anticipo (opcional)',
                    prefixText: '\$ ',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 24),
                Builder(builder: (context) {
                  final monto = double.tryParse(_montoCtrl.text.trim().replaceAll(',', '.'));
                  if (monto == null || monto <= 0) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Ingresá un precio de contado para calcular las cuotas',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                      ),
                    );
                  }
                  final anticipo =
                      double.tryParse(_anticipoCtrl.text.trim().replaceAll(',', '.')) ?? 0;
                  final resultados = calcularCuotas(monto, anticipo, porcentajes);
                  final texto = armarTextoResumenCuotas(monto, anticipo, resultados);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Planes de cuotas',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 10),
                      ...resultados.map((r) => _ResultadoCuotaCard(resultado: r)),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _copiar(texto),
                          icon: const Icon(Icons.copy_all_outlined),
                          label: const Text('Copiar resumen para el cliente'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(texto, style: Theme.of(context).textTheme.bodySmall),
                      ),
                    ],
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// -----------------------------------------------------------------------
/// TARJETA DE RESULTADO
/// -----------------------------------------------------------------------

class _ResultadoCuotaCard extends StatelessWidget {
  final ResultadoCuota resultado;
  const _ResultadoCuotaCard({required this.resultado});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${resultado.cuotas} cuotas',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '+${resultado.porcentaje.toStringAsFixed(1)}% · total '
                    '${_formatoMoneda.format(resultado.totalConRecargo)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text(
              _formatoMoneda.format(resultado.valorCuota),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// -----------------------------------------------------------------------
/// DIÁLOGO: CONFIGURAR PORCENTAJES
/// -----------------------------------------------------------------------

class _EditarPorcentajesDialog extends StatefulWidget {
  final Map<int, double> actuales;
  const _EditarPorcentajesDialog({required this.actuales});

  @override
  State<_EditarPorcentajesDialog> createState() => _EditarPorcentajesDialogState();
}

class _EditarPorcentajesDialogState extends State<_EditarPorcentajesDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Map<int, TextEditingController> _ctrls = {
    for (final n in kCuotasDisponibles)
      n: TextEditingController(text: widget.actuales[n]?.toStringAsFixed(1) ?? '0'),
  };

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String? _validarPorcentaje(String? value) {
    if (value == null || value.trim().isEmpty) return 'Requerido';
    final n = double.tryParse(value.trim().replaceAll(',', '.'));
    if (n == null) return 'Inválido';
    if (n < 0) return 'No puede ser negativo';
    return null;
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;
    final valores = <String, double>{
      for (final n in kCuotasDisponibles)
        'porcentaje$n': double.parse(_ctrls[n]!.text.trim().replaceAll(',', '.')),
    };
    Navigator.of(context).pop(valores);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Porcentajes de recargo'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: kCuotasDisponibles
                .map(
                  (n) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      controller: _ctrls[n],
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(labelText: '% recargo a $n cuotas'),
                      validator: _validarPorcentaje,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardar,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
