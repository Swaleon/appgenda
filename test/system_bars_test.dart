import 'package:appgenda/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Nada queda debajo de los botones de navegación de Android', (t) async {
    // pantalla de 400x800 con 48 px de botones de Android abajo (dibujados sobre la app)
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 800);
    t.view.padding = const FakeViewPadding(bottom: 48);
    t.view.viewPadding = const FakeViewPadding(bottom: 48);
    addTearDown(t.view.reset);

    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => SystemBarsGuard(child: child!),
      home: Builder(builder: (c) {
        ctx = c;
        return Scaffold(
          body: const Align(alignment: Alignment.bottomCenter, child: Text('Abajo del todo')),
          floatingActionButton: FloatingActionButton(onPressed: () {}, child: const Icon(Icons.add)),
        );
      }),
    ));
    expect(t.getRect(find.text('Abajo del todo')).bottom, lessThanOrEqualTo(752));
    expect(t.getRect(find.byType(FloatingActionButton)).bottom, lessThanOrEqualTo(752));

    // hoja inferior
    showModalBottomSheet<void>(
        context: ctx, builder: (_) => const SizedBox(height: 120, child: Center(child: Text('Botón de la hoja'))));
    await t.pumpAndSettle();
    expect(t.getRect(find.byType(BottomSheet)).bottom, lessThanOrEqualTo(752));
  });

  testWidgets('Con el teclado abierto no se deja hueco de más', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(400, 800);
    t.view.viewPadding = const FakeViewPadding(bottom: 48);
    t.view.padding = FakeViewPadding.zero; // el teclado tapa los botones
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => SystemBarsGuard(child: child!),
      home: const Scaffold(
          body: Align(alignment: Alignment.bottomCenter, child: Text('Encima del teclado'))),
    ));
    expect(t.getRect(find.text('Encima del teclado')).bottom, closeTo(500, 1));
  });
}
