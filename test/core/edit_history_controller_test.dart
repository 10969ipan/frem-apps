import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/engine/edit_history_controller.dart';

void main() {
  test('EditHistoryController supports non-destructive undo and redo', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final ctrl = container.read(editHistoryProvider.notifier);
    expect(container.read(editHistoryProvider).canUndo, isFalse);

    final first = container.read(editHistoryProvider).current;
    ctrl.update(first.copyWith(light: first.light.copyWith(exposureEv: 0.35)));
    expect(container.read(editHistoryProvider).current.light.exposureEv, 0.35);
    expect(container.read(editHistoryProvider).canUndo, isTrue);

    ctrl.undo();
    expect(container.read(editHistoryProvider).current.light.exposureEv, 0.0);
    expect(container.read(editHistoryProvider).canRedo, isTrue);

    ctrl.redo();
    expect(container.read(editHistoryProvider).current.light.exposureEv, 0.35);
  });
}
