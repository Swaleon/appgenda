import 'package:appgenda/analysis.dart';
import 'package:appgenda/body3d.dart';
import 'package:appgenda/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('arrastrar el cuerpo lo gira sin cambiar de pestaña ni hacer scroll', (t) async {
    await t.binding.setSurfaceSize(const Size(380, 800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final controller = PageController();
    final scroll = ScrollController();
    Muscle? tapped;
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PageView(
          controller: controller,
          children: [
            ListView(
              controller: scroll,
              children: [
                const SizedBox(height: 40),
                Body3DView(
                  status: const <Muscle, MuscleStatus>{},
                  height: 360,
                  onTap: (m) => tapped = m,
                ),
                const SizedBox(height: 1200),
              ],
            ),
            const Center(child: Text('otra pestaña')),
          ],
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));

    final body = find.byType(Body3DView);
    final state = t.state<Body3DViewState>(body);
    final yaw0 = state.yaw, pitch0 = state.pitch;

    // Arrastre horizontal: gira el cuerpo, la página sigue en la 0
    await t.drag(body, const Offset(-160, 0));
    await t.pump(const Duration(milliseconds: 100));
    expect(controller.page, 0);
    expect(state.yaw, isNot(closeTo(yaw0, .05)));

    // Arrastre vertical: inclina el cuerpo, el scroll no se mueve
    await t.drag(body, const Offset(0, -120));
    await t.pump(const Duration(milliseconds: 100));
    expect(scroll.offset, 0);
    expect(state.pitch, isNot(closeTo(pitch0, .05)));

    // Arrastre en diagonal larga: sigue siendo del modelo
    await t.drag(body, const Offset(180, 90));
    await t.pump(const Duration(milliseconds: 100));
    expect(controller.page, 0);
    expect(scroll.offset, 0);

    // Fuera del cuerpo, el scroll de la página sigue funcionando
    await t.drag(find.byType(ListView), const Offset(0, -300), warnIfMissed: false);
    // (el punto central cae sobre el cuerpo; arrastramos por el margen superior)
    await t.dragFrom(const Offset(190, 20), const Offset(0, -200));
    await t.pump(const Duration(milliseconds: 300));
    expect(scroll.offset, greaterThan(0));

    // Y deslizar fuera del cuerpo cambia de pestaña
    scroll.jumpTo(0);
    await t.pump();
    await t.dragFrom(const Offset(190, 20), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(controller.page, 1);
    expect(tapped, isNull);
  });
}
