import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/firestore_parsing.dart';

/// Nota del negocio (colección `notitas`): pendientes, recordatorios,
/// encargos. Queda el registro de para qué se anotó y qué día se realizó.
class NotitaModel {
  final String id;
  final String titulo;
  final String detalle; // Opcional
  final String motivo; // "Para qué la puse". Opcional

  /// Las importantes se muestran primero y también en el Dashboard.
  final bool importante;

  final DateTime fechaCreacion;

  /// Día en que se realizó. `null` mientras está pendiente.
  final DateTime? fechaRealizada;

  const NotitaModel({
    required this.id,
    required this.titulo,
    this.detalle = '',
    this.motivo = '',
    this.importante = false,
    required this.fechaCreacion,
    this.fechaRealizada,
  });

  bool get realizada => fechaRealizada != null;

  factory NotitaModel.fromMap(Map<String, dynamic> map, String documentId) {
    return NotitaModel(
      id: documentId,
      titulo: (map['titulo'] ?? '').toString(),
      detalle: (map['detalle'] ?? '').toString(),
      motivo: (map['motivo'] ?? '').toString(),
      importante: map['importante'] == true,
      fechaCreacion: leerFechaFirestore(map['fechaCreacion']) ?? DateTime.now(),
      fechaRealizada: leerFechaFirestore(map['fechaRealizada']),
    );
  }

  factory NotitaModel.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return NotitaModel.fromMap(data, doc.id);
  }

  Map<String, dynamic> toMap() {
    return {
      'titulo': titulo,
      'detalle': detalle,
      'motivo': motivo,
      'importante': importante,
      'fechaCreacion': Timestamp.fromDate(fechaCreacion),
      'fechaRealizada': fechaRealizada == null ? null : Timestamp.fromDate(fechaRealizada!),
    };
  }

  /// `fechaRealizada` se pasa con [conFechaRealizada] para poder volverla a
  /// `null` (reabrir una notita), cosa que un parámetro opcional no permite.
  NotitaModel copyWith({
    String? titulo,
    String? detalle,
    String? motivo,
    bool? importante,
    DateTime? fechaCreacion,
  }) {
    return NotitaModel(
      id: id,
      titulo: titulo ?? this.titulo,
      detalle: detalle ?? this.detalle,
      motivo: motivo ?? this.motivo,
      importante: importante ?? this.importante,
      fechaCreacion: fechaCreacion ?? this.fechaCreacion,
      fechaRealizada: fechaRealizada,
    );
  }

  NotitaModel conFechaRealizada(DateTime? fecha) {
    return NotitaModel(
      id: id,
      titulo: titulo,
      detalle: detalle,
      motivo: motivo,
      importante: importante,
      fechaCreacion: fechaCreacion,
      fechaRealizada: fecha,
    );
  }
}

/// Pendientes: importantes primero, después la más nueva arriba.
int compararPendientes(NotitaModel a, NotitaModel b) {
  if (a.importante != b.importante) return a.importante ? -1 : 1;
  return b.fechaCreacion.compareTo(a.fechaCreacion);
}

/// Realizadas: la realizada más recientemente arriba.
int compararRealizadas(NotitaModel a, NotitaModel b) =>
    b.fechaRealizada!.compareTo(a.fechaRealizada!);
