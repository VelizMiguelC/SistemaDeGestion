import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/models/notita_model.dart';

void main() {
  NotitaModel notita(String id,
      {bool importante = false, DateTime? creada, DateTime? realizada}) {
    return NotitaModel(
      id: id,
      titulo: 'Notita $id',
      importante: importante,
      fechaCreacion: creada ?? DateTime(2026, 10, 1),
      fechaRealizada: realizada,
    );
  }

  test('toMap/fromMap conservan todos los campos, incluida la fecha realizada', () {
    final original = NotitaModel(
      id: 'n1',
      titulo: 'Pedir funda',
      detalle: 'iPhone 15 negro',
      motivo: 'Lo pidió Juan',
      importante: true,
      fechaCreacion: DateTime(2026, 10, 14, 9, 30),
      fechaRealizada: DateTime(2026, 10, 16),
    );
    final copia = NotitaModel.fromMap(original.toMap(), 'n1');
    expect(copia.titulo, 'Pedir funda');
    expect(copia.detalle, 'iPhone 15 negro');
    expect(copia.motivo, 'Lo pidió Juan');
    expect(copia.importante, isTrue);
    expect(copia.fechaCreacion, DateTime(2026, 10, 14, 9, 30));
    expect(copia.fechaRealizada, DateTime(2026, 10, 16));
    expect(copia.realizada, isTrue);
  });

  test('conFechaRealizada(null) vuelve la notita a pendiente', () {
    final hecha = notita('a', realizada: DateTime(2026, 10, 16));
    expect(hecha.conFechaRealizada(null).realizada, isFalse);
  });

  test('copyWith no pierde la fecha realizada', () {
    final hecha = notita('a', realizada: DateTime(2026, 10, 16));
    expect(hecha.copyWith(importante: true).fechaRealizada, DateTime(2026, 10, 16));
  });

  test('pendientes: importantes primero, después la más nueva', () {
    final lista = [
      notita('vieja', creada: DateTime(2026, 10, 1)),
      notita('nueva', creada: DateTime(2026, 10, 10)),
      notita('importante', importante: true, creada: DateTime(2026, 9, 1)),
    ]..sort(compararPendientes);
    expect(lista.map((n) => n.id), ['importante', 'nueva', 'vieja']);
  });

  test('realizadas: la realizada más recientemente primero', () {
    final lista = [
      notita('a', realizada: DateTime(2026, 10, 1)),
      notita('b', realizada: DateTime(2026, 10, 15)),
    ]..sort(compararRealizadas);
    expect(lista.map((n) => n.id), ['b', 'a']);
  });
}
