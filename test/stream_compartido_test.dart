import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/utils/stream_compartido.dart';

void main() {
  late StreamController<int> fuente;
  late int vecesCreado;
  late Stream<int> compartido;

  setUp(() {
    vecesCreado = 0;
    fuente = StreamController<int>.broadcast();
    compartido = compartirStream(() {
      vecesCreado++;
      return fuente.stream;
    });
  });

  test('varios oyentes comparten una sola suscripción', () async {
    final a = <int>[];
    final b = <int>[];
    compartido.listen(a.add);
    compartido.listen(b.add);
    fuente.add(1);
    await Future<void>.delayed(Duration.zero);
    expect(vecesCreado, 1);
    expect(a, [1]);
    expect(b, [1]);
  });

  test('un oyente nuevo recibe al instante el último valor', () async {
    compartido.listen((_) {});
    fuente.add(7);
    await Future<void>.delayed(Duration.zero);

    final tarde = <int>[];
    compartido.listen(tarde.add);
    await Future<void>.delayed(Duration.zero);
    expect(tarde, [7]);
    expect(vecesCreado, 1);
  });

  test('la suscripción sigue viva aunque no quede ningún oyente', () async {
    final sub = await Future.value(compartido.listen((_) {}));
    fuente.add(1);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    fuente.add(2);
    await Future<void>.delayed(Duration.zero);

    final nuevo = <int>[];
    compartido.listen(nuevo.add);
    await Future<void>.delayed(Duration.zero);
    expect(nuevo, [2]);
    expect(vecesCreado, 1);
  });

  test('después de un error, el próximo oyente vuelve a suscribirse', () async {
    final errores = <Object>[];
    compartido.listen((_) {}, onError: errores.add);
    fuente.addError('permiso denegado');
    await Future<void>.delayed(Duration.zero);
    expect(errores, ['permiso denegado']);

    compartido.listen((_) {}, onError: (_) {});
    await Future<void>.delayed(Duration.zero);
    expect(vecesCreado, 2);
  });
}
