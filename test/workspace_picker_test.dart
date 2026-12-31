import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frem/core/l10n/app_localizations.dart';
import 'package:frem/core/services/app_startup.dart';
import 'package:frem/core/widgets/workspace_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _Store extends InMemorySharedPreferencesStore {
  _Store()
    : super.withData({
        'flutter.frem_workspace': 'basic',
        'flutter.frem_onboarding_complete': true,
      });

  bool reject = true;
  @override
  Future<bool> setValue(String type, String key, Object value) async {
    if (reject && key == 'flutter.frem_workspace') return false;
    return super.setValue(type, key, value);
  }
}

void main() {
  testWidgets('failed workspace save preserves Basic and allows retry', (
    tester,
  ) async {
    final previous = SharedPreferencesStorePlatform.instance;
    SharedPreferences.setMockInitialValues({});
    final store = _Store();
    SharedPreferencesStorePlatform.instance = store;
    addTearDown(() {
      SharedPreferences.setMockInitialValues({});
      SharedPreferencesStorePlatform.instance = previous;
    });
    final startup = await AppStartup.load();
    expect(startup.workspace, WorkspaceMode.basic);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [startupProvider.overrideWithValue(startup)],
        child: MaterialApp(
          locale: const Locale('id'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => pickWorkspace(context),
                child: const Text('Mode'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Mode'));
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.text('Mode')),
      listen: false,
    );
    await tester.tap(find.text('Studio'));
    await tester.pumpAndSettle();
    expect(container.read(workspaceProvider), WorkspaceMode.basic);
    expect((await AppStartup.load()).workspace, WorkspaceMode.basic);
    expect(find.text('Pilihan gagal disimpan. Coba lagi.'), findsOneWidget);
    expect(
      tester.widget<ListTile>(find.widgetWithText(ListTile, 'Basic')).selected,
      isTrue,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    store.reject = false;
    await tester.tap(find.text('Studio'));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    expect(container.read(workspaceProvider), WorkspaceMode.studio);
    expect((await AppStartup.load()).workspace, WorkspaceMode.studio);
  });
}
