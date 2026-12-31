import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/services/adaptive_performance.dart';

void main() {
  void frames(FramePolicy policy, int count, [int micros = 8000]) {
    for (var i = 0; i < count; i++) {
      policy.frame(micros);
    }
  }

  test('isolated spikes are tolerated, sustained lag reduces load', () {
    final p = FramePolicy();
    frames(p, 7, 24000);
    frames(p, 23);
    expect(p.budget, PreviewBudget.full);
    frames(p, 60, 26000);
    expect(p.budget, PreviewBudget.light);
    frames(p, 119);
    expect(p.budget, PreviewBudget.light);
    frames(p, 1);
    expect(p.budget, PreviewBudget.balanced);
    frames(p, 120);
    expect(p.budget, PreviewBudget.full);
  });

  test('pressure responds immediately and respects manual RAM cap', () {
    final p = FramePolicy(lowRam: true);
    p.pressure();
    expect(p.budget.edge, 540);
    frames(p, 300);
    expect(p.budget.edge, 720);
  });

  test('power and heat apply minimum restrictions until cleared', () {
    final p = FramePolicy();
    p.environment(powerSave: true);
    expect(p.budget.edge, 720);
    p.environment(thermal: 3);
    frames(p, 240);
    expect(p.budget.edge, 540);
    p.environment(thermal: 2);
    frames(p, 240);
    expect(p.budget.edge, 720);
    p.environment(lowMemory: true);
    expect(p.budget.edge, 540);
    p.environment();
    frames(p, 240);
    expect(p.budget.edge, 1080);
  });
}
