import 'dart:async';

/// Devuelve un stream que comparte UNA sola suscripción a [crear] entre
/// todas las pantallas que lo escuchen, y que le entrega al instante el
/// último valor conocido a cada pantalla nueva.
///
/// Sin esto, cada `provider.stream` creaba una consulta nueva a Firestore:
/// cada vez que una pantalla se redibujaba (o cambiaba un StreamBuilder de
/// más arriba) se volvía a bajar la colección entera, y al entrar a una
/// sección había que esperar la red otra vez aunque los datos ya estuvieran.
///
/// La suscripción queda viva mientras dure la app (los providers viven
/// arriba de todo), así los datos siguen al día aunque no haya ninguna
/// pantalla mirándolos. Si la consulta falla (por ejemplo al cerrar sesión,
/// Firestore corta el listener por permisos) se descarta, y el próximo
/// oyente vuelve a suscribirse.
Stream<T> compartirStream<T>(Stream<T> Function() crear) {
  final oyentes = <MultiStreamController<T>>{};
  StreamSubscription<T>? suscripcion;
  late T ultimo;
  var tieneValor = false;

  return Stream<T>.multi((oyente) {
    oyentes.add(oyente);
    oyente.onCancel = () => oyentes.remove(oyente);
    if (tieneValor) oyente.add(ultimo);

    suscripcion ??= crear().listen(
      (valor) {
        ultimo = valor;
        tieneValor = true;
        for (final o in oyentes.toList()) {
          o.add(valor);
        }
      },
      onError: (Object error, StackTrace stack) {
        for (final o in oyentes.toList()) {
          o.addError(error, stack);
        }
        suscripcion?.cancel();
        suscripcion = null;
      },
    );
  });
}
