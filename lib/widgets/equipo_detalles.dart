import 'package:flutter/material.dart';

import '../config/app_config.dart';

/// Campo "Detalles" de los formularios de iPhone y Android: lo que hay que
/// aclarar del equipo (una batería cambiada, una marca en el vidrio). El bot
/// de WhatsApp, si hay, se lo dice al cliente: acá no van notas privadas.
class EquipoDetallesField extends StatelessWidget {
  final TextEditingController controller;
  const EquipoDetallesField({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      minLines: 1,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(
        labelText: 'Detalles (opcional)',
        hintText: 'Ej: batería cambiada, sale como desconocida',
        helperText: AppConfig.tieneBot ? 'El bot se lo aclara al cliente' : null,
      ),
    );
  }
}

/// Los detalles en la tarjeta de un equipo. No ocupa lugar si no hay.
class EquipoDetallesTexto extends StatelessWidget {
  final String detalles;
  const EquipoDetallesTexto(this.detalles, {super.key});

  @override
  Widget build(BuildContext context) {
    if (detalles.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8, right: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline, size: 14),
          ),
          const SizedBox(width: 6),
          Expanded(child: Text(detalles, style: Theme.of(context).textTheme.bodySmall)),
        ],
      ),
    );
  }
}
