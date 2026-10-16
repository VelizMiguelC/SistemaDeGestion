import '../models/android_model.dart';
import '../models/deuda_model.dart';
import '../models/iphone_model.dart';
import '../models/pago_model.dart';

/// Resultado de las funciones de este archivo: ingreso y costo reconocidos
/// en un período, ya combinando ventas de contado y (según la función) la
/// porción cobrada de ventas financiadas.
///
/// Todas las funciones cuentan solo la parte del dueño: en un equipo
/// compartido con un socio, ingreso y costo se multiplican por
/// `fraccionPropia` (50/50 → 50%), así la ganancia que queda es la propia.
class IngresosCostoPeriodo {
  final double ingresos;
  final double costo;
  const IngresosCostoPeriodo({required this.ingresos, required this.costo});
}

/// Calcula el ingreso y el costo "reconocidos" en un período.
///
/// El costo depende de cómo se vendió:
/// - Venta de contado (equipo sin cuenta vinculada en `deudas`): costo e
///   ingreso se reconocen juntos, íntegros, el día de la venta.
/// - Venta financiada (equipo vinculado a una cuenta vía
///   `idEquipoVinculado`, ver `deuda_model.dart`): el costo NO se
///   descuenta el día de la venta -recién no se cobró nada todavía-. Se
///   descuenta de una sola vez el día en que la cuenta queda saldada por
///   completo (la fecha del pago cuyo monto acumulado alcanza
///   `montoTotal`). Si la cuenta nunca se termina de pagar, el costo no se
///   descuenta nunca. Esto evita que una venta en cuotas recién hecha (sin
///   nada cobrado todavía) aparezca restando costo sin haber entrado un
///   peso -para ver el costo prorrateado a medida que se cobra cada cuota,
///   en vez de todo de una vez al saldarse, ver
///   [calcularIngresosCostoSuavizado]-.
///
/// El ingreso depende de cómo se vendió:
/// - Venta de contado: se reconoce íntegro el día de la venta, junto con
///   el costo.
/// - Venta financiada: el ingreso NO se reconoce en la fecha de venta
///   -queda en $0 hasta que empiece a cobrarse-. Cada pago de esa cuenta
///   (colección `pagos`) reconoce, en la fecha en que se cobró, su monto
///   en pesos convertido a USD con la cotización del dólar blue guardada
///   en ESE pago (`PagoModel.tasaBlue`, cargada al momento de registrarlo
///   -ver `_RegistrarPagoDialog` en finanzas_screen.dart-), no con la
///   cotización de hoy. Así la devaluación del peso mientras la cuenta
///   está en curso no distorsiona el balance. Un pago sin cotización
///   guardada (no debería pasar en pagos nuevos) no se puede convertir y
///   se ignora.
IngresosCostoPeriodo calcularIngresosCosto({
  required List<IPhoneModel> iphones,
  required List<AndroidModel> androids,
  required List<DeudaModel> deudas,
  required List<PagoModel> pagos,
  required bool Function(DateTime fecha) enPeriodo,
}) {
  final deudaPorEquipo = <String, DeudaModel>{
    for (final d in deudas)
      if (d.idEquipoVinculado != null) d.idEquipoVinculado!: d,
  };
  final costoPorEquipo = <String, double>{
    for (final e in iphones) e.id: e.costoPropio,
    for (final e in androids) e.id: e.costoPropio,
  };
  final fraccionPorEquipo = <String, double>{
    for (final e in iphones) e.id: e.fraccionPropia,
    for (final e in androids) e.id: e.fraccionPropia,
  };

  double ingresos = 0;
  double costo = 0;

  for (final e in iphones) {
    if (!e.vendido || e.fechaVenta == null || !enPeriodo(e.fechaVenta!)) continue;
    if (deudaPorEquipo.containsKey(e.id)) continue; // financiado: se resuelve más abajo
    costo += e.costoPropio;
    ingresos += e.precioVentaPropio ?? 0;
  }
  for (final e in androids) {
    if (!e.vendido || e.fechaVenta == null || !enPeriodo(e.fechaVenta!)) continue;
    if (deudaPorEquipo.containsKey(e.id)) continue;
    costo += e.costoPropio;
    ingresos += e.precioVentaPropio ?? 0;
  }

  final deudaPorId = <String, DeudaModel>{for (final d in deudas) d.id: d};
  final pagosPorDeuda = <String, List<PagoModel>>{};
  for (final pago in pagos) {
    final deuda = deudaPorId[pago.idDeuda];
    if (deuda == null || deuda.idEquipoVinculado == null) continue;
    pagosPorDeuda.putIfAbsent(pago.idDeuda, () => []).add(pago);
    if (!enPeriodo(pago.fechaPago)) continue;
    final tasa = pago.tasaBlue;
    if (tasa == null || tasa <= 0) continue; // sin cotización guardada: no se puede convertir
    ingresos += pago.montoAbonado / tasa * (fraccionPorEquipo[deuda.idEquipoVinculado] ?? 1);
  }

  // Costo de las ventas financiadas: se reconoce de una sola vez, en la
  // fecha del pago que hace que lo abonado alcance el total de la cuenta.
  for (final deuda in deudas) {
    final idEquipo = deuda.idEquipoVinculado;
    if (idEquipo == null || deuda.montoTotal <= 0) continue;
    final costoEquipo = costoPorEquipo[idEquipo];
    if (costoEquipo == null) continue;
    final pagosOrdenados = [...?pagosPorDeuda[deuda.id]]
      ..sort((a, b) => a.fechaPago.compareTo(b.fechaPago));
    double acumulado = 0;
    for (final pago in pagosOrdenados) {
      acumulado += pago.montoAbonado;
      if (acumulado >= deuda.montoTotal) {
        if (enPeriodo(pago.fechaPago)) costo += costoEquipo;
        break;
      }
    }
  }

  return IngresosCostoPeriodo(ingresos: ingresos, costo: costo);
}

/// Variante "operativa" de [calcularIngresosCosto], usada solo para el
/// gráfico de Ganancia operativa (`_GananciaOperativaChart` en
/// reportes_screen.dart).
///
/// Acá el costo de una venta financiada se reparte a medida que se cobra
/// cada cuota -en la misma proporción que representa el pago sobre el
/// total de la cuenta en pesos, un cociente sin unidades que no mezcla
/// monedas-, en vez de descontarse de una sola vez el día en que la cuenta
/// queda saldada.
///
/// Sirve para ver mes a mes cuánto generó el negocio realmente, prorrateando
/// el costo en vez de que aparezca todo junto en el mes en que se termina
/// de cobrar la cuenta -esa distinción más conservadora (costo completo al
/// saldarse) es justamente la que ya muestran los KPIs de arriba y
/// [calcularIngresosCosto]-.
IngresosCostoPeriodo calcularIngresosCostoSuavizado({
  required List<IPhoneModel> iphones,
  required List<AndroidModel> androids,
  required List<DeudaModel> deudas,
  required List<PagoModel> pagos,
  required bool Function(DateTime fecha) enPeriodo,
}) {
  final deudaPorEquipo = <String, DeudaModel>{
    for (final d in deudas)
      if (d.idEquipoVinculado != null) d.idEquipoVinculado!: d,
  };
  final costoPorEquipo = <String, double>{
    for (final e in iphones) e.id: e.costoPropio,
    for (final e in androids) e.id: e.costoPropio,
  };
  final fraccionPorEquipo = <String, double>{
    for (final e in iphones) e.id: e.fraccionPropia,
    for (final e in androids) e.id: e.fraccionPropia,
  };

  double ingresos = 0;
  double costo = 0;

  for (final e in iphones) {
    if (!e.vendido || e.fechaVenta == null) continue;
    if (deudaPorEquipo.containsKey(e.id)) continue; // financiada: se reparte por pago
    if (!enPeriodo(e.fechaVenta!)) continue;
    ingresos += e.precioVentaPropio ?? 0;
    costo += e.costoPropio;
  }
  for (final e in androids) {
    if (!e.vendido || e.fechaVenta == null) continue;
    if (deudaPorEquipo.containsKey(e.id)) continue;
    if (!enPeriodo(e.fechaVenta!)) continue;
    ingresos += e.precioVentaPropio ?? 0;
    costo += e.costoPropio;
  }

  final deudaPorId = <String, DeudaModel>{for (final d in deudas) d.id: d};
  for (final pago in pagos) {
    final deuda = deudaPorId[pago.idDeuda];
    if (deuda == null || deuda.idEquipoVinculado == null) continue;
    if (!enPeriodo(pago.fechaPago)) continue;
    final tasa = pago.tasaBlue;
    if (tasa == null || tasa <= 0) continue;
    if (deuda.montoTotal <= 0) continue;
    final costoEquipo = costoPorEquipo[deuda.idEquipoVinculado];
    if (costoEquipo == null) continue;
    ingresos += pago.montoAbonado / tasa * (fraccionPorEquipo[deuda.idEquipoVinculado] ?? 1);
    costo += (pago.montoAbonado / deuda.montoTotal) * costoEquipo;
  }

  return IngresosCostoPeriodo(ingresos: ingresos, costo: costo);
}

/// Ingreso y costo de las ventas **de contado únicamente**: a diferencia de
/// [calcularIngresosCosto] y [calcularIngresosCostoSuavizado], acá un
/// equipo financiado (vinculado a una cuenta, esté pagada o no) se excluye
/// por completo -no se cuenta ni su costo ni su ingreso, ni siquiera
/// prorrateado-.
///
/// Sirve para la sección "Solo ventas de contado" de Reportes: una foto
/// simple de lo que realmente vendiste y cobraste, sin el ruido de que un
/// equipo financiado aparezca descontando costo antes de haber cobrado
/// nada.
IngresosCostoPeriodo calcularIngresosCostoContado({
  required List<IPhoneModel> iphones,
  required List<AndroidModel> androids,
  required List<DeudaModel> deudas,
  required bool Function(DateTime fecha) enPeriodo,
}) {
  final idsFinanciados = <String>{
    for (final d in deudas)
      if (d.idEquipoVinculado != null) d.idEquipoVinculado!,
  };

  double ingresos = 0;
  double costo = 0;

  for (final e in iphones) {
    if (!e.vendido || e.fechaVenta == null) continue;
    if (idsFinanciados.contains(e.id)) continue;
    if (!enPeriodo(e.fechaVenta!)) continue;
    ingresos += e.precioVentaPropio ?? 0;
    costo += e.costoPropio;
  }
  for (final e in androids) {
    if (!e.vendido || e.fechaVenta == null) continue;
    if (idsFinanciados.contains(e.id)) continue;
    if (!enPeriodo(e.fechaVenta!)) continue;
    ingresos += e.precioVentaPropio ?? 0;
    costo += e.costoPropio;
  }

  return IngresosCostoPeriodo(ingresos: ingresos, costo: costo);
}
