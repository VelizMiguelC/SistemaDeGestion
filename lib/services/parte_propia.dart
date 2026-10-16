import '../models/android_model.dart';
import '../models/deuda_model.dart';
import '../models/iphone_model.dart';

/// Fracción propia (0 a 1) de cada equipo, indexada por id. Ver
/// `IPhoneModel.fraccionPropia` / `AndroidModel.fraccionPropia`.
Map<String, double> fraccionPropiaPorEquipo(
  List<IPhoneModel> iphones,
  List<AndroidModel> androids,
) =>
    {
      for (final e in iphones) e.id: e.fraccionPropia,
      for (final e in androids) e.id: e.fraccionPropia,
    };

/// Parte de una cuenta que le corresponde al dueño: la del equipo vinculado
/// si es la venta financiada de un equipo compartido, 1 en cualquier otro caso.
double fraccionPropiaDeDeuda(DeudaModel deuda, Map<String, double> fracciones) {
  final id = deuda.idEquipoVinculado;
  return id == null ? 1 : fracciones[id] ?? 1;
}

/// Saldo pendiente de la cuenta que le corresponde al dueño (ARS).
double saldoPendientePropio(DeudaModel deuda, Map<String, double> fracciones) =>
    deuda.saldoPendiente * fraccionPropiaDeDeuda(deuda, fracciones);
