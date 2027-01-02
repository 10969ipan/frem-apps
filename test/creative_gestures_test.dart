import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/edit_history_controller.dart';
import 'package:frem/core/models/creative_layer.dart';
import 'package:frem/core/models/edit_config.dart';
import 'package:frem/features/editor/creative/creative_tools.dart';

void main() {
  for (final kind in [LayerKind.text, LayerKind.box]) {
    testWidgets('Pinch and undo on ${kind.name}', (tester) async {
      final scope = ProviderContainer();
      addTearDown(scope.dispose);
      final ctrl = scope.read(editHistoryProvider.notifier);
      final original = EditConfig(
        layers: [CreativeLayer(kind: kind, text: 'Hi', size: .2)],
      );
      ctrl.loadSession('photo', original);
      var selected = 0;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
            home: Center(
              child: SizedBox.square(
                dimension: 300,
                child: CreativeOverlay(
                  selected: 0,
                  select: (i) => selected = i,
                ),
              ),
            ),
          ),
        ),
      );
      final center = tester.getCenter(find.byType(CreativeOverlay));
      final left = await tester.startGesture(center - const Offset(30, 0));
      final right = await tester.startGesture(center + const Offset(30, 0));
      await left.moveBy(const Offset(-15, 0));
      await right.moveBy(const Offset(15, 0));
      await tester.pump();
      expect(
        scope.read(editHistoryProvider).current.layers.single.size,
        closeTo(.3, .001),
      );
      await left.moveBy(const Offset(25, 0));
      await right.moveBy(const Offset(-25, 0));
      await right.up();
      await left.up();
      await tester.pump();
      final state = scope.read(editHistoryProvider);
      expect(state.current.layers.single.size, closeTo(.2 * 40 / 60, .001));
      expect(state.undoStack.length, 1);
      ctrl.undo();
      expect(scope.read(editHistoryProvider).current, same(original));
      if (kind == LayerKind.box) {
        await tester.pump();
        await tester.dragFrom(
          center + const Offset(33, 33),
          const Offset(33, 33),
        );
        final box = scope.read(editHistoryProvider).current.layers.single;
        expect(box.size, .2);
        expect(box.stretchX, closeTo(1.55, .001));
        expect(box.stretchY, closeTo(1.55, .001));
        expect(box.x, greaterThan(.5));
        ctrl.undo();
        await tester.pump();
        await tester.dragFrom(
          center + const Offset(33, 0),
          const Offset(33, 10),
        );
        final wide = scope.read(editHistoryProvider).current.layers.single;
        expect(wide.stretchX, greaterThan(1));
        expect(wide.stretchY, 1);
        expect(wide.y, .5);
        expect(wide.x, closeTo(.555, .001));
        ctrl.loadSession(
          'rotated',
          EditConfig(
            layers: [
              original.layers.single.change({'angle': 90}),
            ],
          ),
        );
        await tester.pump();
        await tester.dragFrom(
          center + const Offset(-33, 0),
          const Offset(-30, 0),
        );
        final tall = scope.read(editHistoryProvider).current.layers.single;
        expect(tall.stretchY, closeTo(1.5, .001));
        expect(tall.stretchX, 1);
        expect(tall.x, closeTo(.45, .001));
        expect(tall.angle, 90);
        ctrl.loadSession('photo', original);
        await tester.pump();
      }
      expect(
        find.byIcon(Icons.edit_outlined),
        kind == LayerKind.text ? findsOneWidget : findsNothing,
      );
      expect(find.byKey(const ValueKey('canvas-rotate')), findsOneWidget);
      await tester.tap(find.byIcon(Icons.rotate_right));
      await tester.pump();
      expect(scope.read(editHistoryProvider).current.layers.single.angle, 90);
      await tester.tap(find.byIcon(Icons.copy));
      await tester.pump();
      expect(scope.read(editHistoryProvider).current.layers.length, 2);
      selected = 0;
      await tester.tapAt(center);
      await tester.pump();
      expect(selected, 1);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      expect(scope.read(editHistoryProvider).current.layers.length, 1);
      // Let the double-tap recognizer finish tracking the last pointer.
      await tester.pump(const Duration(milliseconds: 350));
    });
  }
}
