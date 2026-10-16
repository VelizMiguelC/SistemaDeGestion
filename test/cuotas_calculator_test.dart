import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/services/cuotas_calculator.dart';

void main() {
  group('calcularCuotas', () {
    test('sin anticipo, reparte el total con recargo en partes iguales', () {
      final resultados = calcularCuotas(100000, 0, {3: 10, 6: 20, 9: 30, 12: 40});

      final r3 = resultados.firstWhere((r) => r.cuotas == 3);
      expect(r3.totalConRecargo, closeTo(110000, 0.01)); // 100.000 * 1.10
      expect(r3.valorCuota, closeTo(110000 / 3, 0.01));

      final r12 = resultados.firstWhere((r) => r.cuotas == 12);
      expect(r12.totalConRecargo, closeTo(140000, 0.01)); // 100.000 * 1.40
      expect(r12.valorCuota, closeTo(140000 / 12, 0.01));
    });

    test('el anticipo se descuenta del total con recargo, no del precio base', () {
      final resultados = calcularCuotas(100000, 20000, {3: 10, 6: 0, 9: 0, 12: 0});
      final r3 = resultados.firstWhere((r) => r.cuotas == 3);
      // Total con recargo: 110.000. Menos 20.000 de anticipo: 90.000 / 3.
      expect(r3.saldoAFinanciar, closeTo(90000, 0.01));
      expect(r3.valorCuota, closeTo(30000, 0.01));
    });

    test('un anticipo mayor al total con recargo no da cuotas negativas', () {
      final resultados = calcularCuotas(100000, 500000, {3: 0, 6: 0, 9: 0, 12: 0});
      for (final r in resultados) {
        expect(r.saldoAFinanciar, 0);
        expect(r.valorCuota, 0);
      }
    });

    test('porcentaje no configurado (ausente del mapa) se trata como 0', () {
      final resultados = calcularCuotas(100000, 0, const {});
      for (final r in resultados) {
        expect(r.porcentaje, 0);
        expect(r.totalConRecargo, 100000);
      }
    });

    test('siempre devuelve las 4 cantidades de cuotas soportadas', () {
      final resultados = calcularCuotas(100000, 0, const {});
      expect(resultados.map((r) => r.cuotas).toList(), kCuotasDisponibles);
    });
  });

  group('armarTextoResumenCuotas', () {
    test('incluye el precio de contado y cada plan de cuotas', () {
      final resultados = calcularCuotas(100000, 0, {3: 10, 6: 0, 9: 0, 12: 0});
      final texto = armarTextoResumenCuotas(100000, 0, resultados);

      expect(texto, contains('Precio de contado'));
      expect(texto, contains('3 cuotas de'));
      expect(texto, contains('12 cuotas de'));
      expect(texto, isNot(contains('Anticipo')));
    });

    test('menciona el anticipo solo cuando es mayor a cero', () {
      final resultados = calcularCuotas(100000, 20000, {3: 0, 6: 0, 9: 0, 12: 0});
      final texto = armarTextoResumenCuotas(100000, 20000, resultados);
      expect(texto, contains('Anticipo'));
    });
  });
}
