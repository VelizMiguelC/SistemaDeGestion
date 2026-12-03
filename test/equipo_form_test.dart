import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/main.dart';
import 'package:inventario_app/models/iphone_model.dart';
import 'package:inventario_app/screens/iphones_screen.dart';
import 'package:provider/provider.dart';

/// No toca Firestore: se queda con lo que el formulario mandó a guardar.
class _StockFalso extends ChangeNotifier implements IPhoneStockProvider {
  IPhoneModel? guardado;

  @override
  Future<void> agregar(IPhoneModel iphone) async => guardado = iphone;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FirebaseFalso extends MockFirebaseApp {
  @override
  Future<List<CoreInitializeResponse>> initializeCore() async => [
        CoreInitializeResponse(
          name: defaultFirebaseAppName,
          options: CoreFirebaseOptions(
            apiKey: '1',
            projectId: '1',
            appId: '1',
            messagingSenderId: '1',
            storageBucket: 'prueba',
          ),
          pluginConstants: {},
        ),
      ];
}

void main() {
  // El campo de fotos pide Firebase apenas se dibuja.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestFirebaseCoreHostApi.setUp(_FirebaseFalso());
    await Firebase.initializeApp();
  });

  testWidgets('un usado que no muestra la batería se guarda con su detalle', (tester) async {
    tester.view.physicalSize = const Size(400, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final stock = _StockFalso();
    await tester.pumpWidget(
      ChangeNotifierProvider<IPhoneStockProvider>.value(
        value: stock,
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: const Scaffold(body: IPhoneFormSheet()),
        ),
      ),
    );

    Future<void> escribir(String campo, String texto) =>
        tester.enterText(find.widgetWithText(TextFormField, campo), texto);
    await escribir('IMEI', '356789101234563');
    await escribir('Modelo', 'iPhone 11');
    await escribir('Capacidad', '64GB');
    await escribir('Color', 'Negro');
    await escribir('Batería (%)', '');
    await escribir('Detalles (opcional)', ' Batería cambiada, sale como desconocida ');
    await escribir('Costo', '150');
    await tester.pump();

    await tester.tap(find.text('Guardar equipo'));
    await tester.pump();

    expect(stock.guardado?.bateria, 0);
    expect(stock.guardado?.detalles, 'Batería cambiada, sale como desconocida');
  });
}
