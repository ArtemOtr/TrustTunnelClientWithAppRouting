import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trusttunnel/common/localization/localization.dart';
import 'package:trusttunnel/common/theme/light_theme.dart';
import 'package:trusttunnel/feature/settings/app_routing/app_routing_screen.dart';
import 'package:vpn_plugin/app_routing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('vpn_plugin/app_routing');
  final calls = <MethodCall>[];
  var failLoad = false;
  var failSave = false;
  var mode = 'bypass';
  var selected = <String>[];

  setUp(() {
    calls.clear();
    failLoad = false;
    failSave = false;
    mode = 'bypass';
    selected = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'getSettings':
          if (failLoad) throw PlatformException(code: 'test');
          return {'mode': mode, 'packages': selected};
        case 'getApps':
          return [
            {'packageName': 'org.browser', 'name': 'Browser', 'system': false},
            {'packageName': 'org.chat', 'name': 'Chat', 'system': false},
            {'packageName': 'org.system', 'name': 'System app', 'system': true},
          ];
        case 'saveSettings':
          if (failSave) throw PlatformException(code: 'test');
          final args = call.arguments as Map<Object?, Object?>;
          mode = args['mode']! as String;
          selected = (args['packages']! as List<Object?>).cast<String>();
          return null;
      }
      throw MissingPluginException();
    });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
  );

  Future<void> pumpScreen(WidgetTester tester, {Locale locale = const Locale('en')}) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: LightTheme().data,
        locale: locale,
        supportedLocales: Localization.supportedLocales,
        localizationsDelegates: Localization.localizationDelegates,
        home: const AppRoutingScreen(),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('default is bypass with no selected apps', () async {
    final settings = await const AppRoutingApi().load();
    expect(settings.mode, AppRoutingMode.bypass);
    expect(settings.packages, isEmpty);
  });

  test('both modes round trip through Android channel', () async {
    for (final value in AppRoutingMode.values) {
      await const AppRoutingApi().save(AppRoutingSettings(mode: value, packages: {'org.chat', 'org.browser'}));
      final loaded = await const AppRoutingApi().load();
      expect(loaded.mode, value);
      expect(loaded.packages, {'org.chat', 'org.browser'});
    }
  });

  test('empty only mode never reaches Android save', () {
    expect(() => const AppRoutingApi().save(const AppRoutingSettings(mode: AppRoutingMode.only)), throwsArgumentError);
    expect(calls, isEmpty);
  });

  test('app search matches labels and package names case insensitively', () {
    const app = RoutingApp(packageName: 'org.browser', name: 'Web Browser');
    expect(app.matches(' WEB '), isTrue);
    expect(app.matches('ORG.BROW'), isTrue);
    expect(app.matches('chat'), isFalse);
  });

  testWidgets('load, search, select and save bypass list', (tester) async {
    await pumpScreen(tester);
    expect(find.text('Browser'), findsOneWidget);
    expect(find.text('System app'), findsNothing);
    await tester.enterText(find.byType(TextField), 'ORG.CHAT');
    await tester.pumpAndSettle();
    expect(find.text('Browser'), findsNothing);
    await tester.ensureVisible(find.text('Chat'));
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(mode, 'bypass');
    expect(selected, ['org.chat']);
    expect(find.text('Saved. Reconnect VPN to apply app routing.'), findsWidgets);
  });

  testWidgets('only mode requires a selection', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byType(DropdownButtonFormField<AppRoutingMode>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Only selected apps use VPN').last);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tester.ensureVisible(find.text('Browser'));
    await tester.tap(find.text('Browser'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(mode, 'only');
    expect(selected, ['org.browser']);
  });

  testWidgets('selected system apps remain visible and survive searches', (tester) async {
    selected = ['org.system'];
    await pumpScreen(tester);
    expect(find.text('System app'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'browser');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(selected, ['org.system']);
  });

  testWidgets('load error can be retried', (tester) async {
    failLoad = true;
    await pumpScreen(tester);
    expect(find.text('Could not load apps or routing settings.'), findsOneWidget);
    failLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Browser'), findsOneWidget);
  });

  testWidgets('failed save keeps selection and shows error', (tester) async {
    await pumpScreen(tester);
    failSave = true;
    await tester.ensureVisible(find.text('Chat'));
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save. Check the selection and try again.'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byKey(const ValueKey('org.chat'))).value, isTrue);
  });

  testWidgets('Russian UI and system app switch', (tester) async {
    await pumpScreen(tester, locale: const Locale('ru'));
    expect(find.text('Маршрутизация приложений'), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('System app'), 150, scrollable: find.byType(Scrollable).first);
    expect(find.text('System app'), findsOneWidget);
  });

  testWidgets('empty bypass list restores default routing', (tester) async {
    selected = ['org.chat'];
    await pumpScreen(tester);
    await tester.tap(find.text('Clear selection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    expect(mode, 'bypass');
  });

  testWidgets('removed selections cannot accidentally enable empty only mode', (tester) async {
    mode = 'only';
    selected = ['org.uninstalled'];
    await pumpScreen(tester);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    expect(calls.where((call) => call.method == 'saveSettings'), isEmpty);
  });

  testWidgets('viewing settings never writes them', (tester) async {
    selected = ['org.chat'];
    await pumpScreen(tester);
    expect(calls.map((call) => call.method), ['getSettings', 'getApps']);
  });

  testWidgets('narrow Russian screen remains scrollable with keyboard', (tester) async {
    await pumpScreen(tester, locale: const Locale('ru'));
    await tester.binding.setSurfaceSize(const Size(320, 568));
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'chat');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Chat'), 100, scrollable: find.byType(Scrollable).first);
    expect(find.text('Chat'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('back asks before discarding unsaved changes', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: LightTheme().data,
        locale: const Locale('en'),
        supportedLocales: Localization.supportedLocales,
        localizationsDelegates: Localization.localizationDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AppRoutingScreen())),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Chat'));
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    expect(find.text('Discard app routing changes?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AppRoutingScreen), findsOneWidget);
    await tester.tap(find.byType(IconButton).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(AppRoutingScreen), findsNothing);
    expect(calls.where((call) => call.method == 'saveSettings'), isEmpty);
  });
}
