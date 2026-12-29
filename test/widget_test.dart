import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/app/app.dart';

void main() {
  testWidgets('Frem app launches splash screen and navigates to language selection',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FremApp()));
    await tester.pumpAndSettle();

    expect(find.text('frem'), findsOneWidget);
    expect(find.text('Mulai Mengedit'), findsOneWidget);

    await tester.tap(find.text('Mulai Mengedit'));
    await tester.pumpAndSettle();

    expect(find.text('Pilih Bahasa'), findsOneWidget);
  });
}
