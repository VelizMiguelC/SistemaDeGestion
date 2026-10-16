import 'package:intl/intl.dart';

final _formatoMoneda = NumberFormat.currency(locale: 'es_AR', symbol: '\$', decimalDigits: 0);

/// Cantidades de cuotas soportadas. Agregar un valor acá alcanza para que
/// aparezca tanto en la calculadora como en el diálogo de configuración
/// (`cuotas_screen.dart`).
const List<int> kCuotasDisponibles = [3, 6, 9, 12];

/// Resultado del cálculo para una cantidad de cuotas puntual.
///
/// El recargo se aplica sobre el precio de contado completo (no solo
/// sobre lo que queda después del anticipo) -es lo que cubre el costo de
/// financiar TODA la venta-; el anticipo después se descuenta de ese total
/// y el resto se reparte en cuotas iguales.
class ResultadoCuota {
  final int cuotas;
  final double porcentaje;
  final double totalConRecargo;
  final double saldoAFinanciar;
  final double valorCuota;

  const ResultadoCuota({
    required this.cuotas,
    required this.porcentaje,
    required this.totalConRecargo,
    required this.saldoAFinanciar,
    required this.valorCuota,
  });
}

List<ResultadoCuota> calcularCuotas(
  double monto,
  double anticipo,
  Map<int, double> porcentajes,
) {
  return kCuotasDisponibles.map((n) {
    final porcentaje = porcentajes[n] ?? 0;
    final totalConRecargo = monto * (1 + porcentaje / 100);
    final saldo = (totalConRecargo - anticipo).clamp(0, double.infinity).toDouble();
    return ResultadoCuota(
      cuotas: n,
      porcentaje: porcentaje,
      totalConRecargo: totalConRecargo,
      saldoAFinanciar: saldo,
      valorCuota: saldo / n,
    );
  }).toList();
}

/// Arma el texto listo para copiar y mandarle al cliente (WhatsApp, etc.).
String armarTextoResumenCuotas(double monto, double anticipo, List<ResultadoCuota> resultados) {
  final buffer = StringBuffer()
    ..writeln('💳 Plan de cuotas')
    ..writeln('Precio de contado: ${_formatoMoneda.format(monto)}');
  if (anticipo > 0) {
    buffer.writeln('Anticipo: ${_formatoMoneda.format(anticipo)}');
  }
  buffer.writeln();
  for (final r in resultados) {
    buffer.writeln('${r.cuotas} cuotas de ${_formatoMoneda.format(r.valorCuota)}');
  }
  return buffer.toString().trim();
}
