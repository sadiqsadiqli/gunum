// Ekranları real şriftlə çəkir: test/shots/*.png. Yeniləmək üçün: flutter test --update-goldens
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunum/main.dart';
import 'package:gunum/screens/share_screen.dart';
import 'package:gunum/store.dart';

Future<void> _fonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(f['family'] as String);
    for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(a['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_fonts);

  Future<void> shot(WidgetTester t, String name) async {
    await t.pumpAndSettle();
    await expectLater(find.byType(GunumApp), matchesGoldenFile('shots/$name.png'));
  }

  void reset(WidgetTester t, {double w = 390, double h = 844, double text = 1}) {
    t.view.physicalSize = Size(w * 2, h * 2);
    t.view.devicePixelRatio = 2;
    t.view.padding = const FakeViewPadding(top: 64, bottom: 40);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('gunum/platform'), (c) async => switch (c.method) {
          'notificationsAllowed' => true,
          'batteryUnrestricted' => false,
          _ => null,
        });
    store
      ..accounts = []
      ..activeId = null
      ..clock = () => DateTime(2026, 12, 22, 10);
  }

  Future<void> fill() async {
    await store.createAccount('Aysel');
    final d = store.today;
    await store.addTask(title: 'Müştəriyə təqdimatı göndər', date: d, time: '14:30', high: true, remind: true);
    await store.addTask(title: 'Bazarlıq et', date: d, time: '18:00', remind: true);
    await store.addTask(title: 'Anama zəng vur', date: d);
    await store.addTask(title: 'Gülləri sula', date: null);
    await store.addHabit(title: '10 səhifə kitab oxu', remindTime: '21:30');
    await store.addHabit(title: '30 dəqiqə gəzinti');
    await store.toggleTask(store.tasks.values.firstWhere((t) => t.title == 'Anama zəng vur'));
    await store.toggleHabit(store.habits.values.last, d);
    await store.addGoal(title: 'Yeni ilə qədər 5 kitab oxu', target: 5, unit: 'kitab');
    store.setGoalProgress(store.goals.values.single, 3);
  }

  testWidgets('axın və ekranlar', (t) async {
    reset(t);
    await t.pumpWidget(const GunumApp());
    await shot(t, '01_welcome');
    await t.tap(find.text('Günə başla'));
    await t.pumpAndSettle();
    expect(find.text('Adınızı yazın.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Aysel');
    await t.tap(find.text('Günə başla'));
    await shot(t, '02_empty');

    // Şablon paketi
    await t.tap(find.text('Hamısı'));
    await shot(t, '03_templates');
    await t.tap(find.text('Səhər rutini'));
    await shot(t, '04_pack');
    await t.tap(find.text('4 şablonu əlavə et'));
    await t.pumpAndSettle();
    expect(store.habits.length, 4);
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();

    // Yeni tapşırıq
    await t.tap(find.byKey(const Key('add')));
    await shot(t, '05_editor');
    await t.enterText(find.byType(TextField), 'Hesabatı bitir');
    await t.tap(find.text('Əlavə et'));
    await t.pumpAndSettle();
    expect(store.tasks.values.single.title, 'Hesabatı bitir');
  });

  testWidgets('dolu ekranlar', (t) async {
    reset(t);
    await fill();
    await t.pumpWidget(const GunumApp());
    await shot(t, '06_today');
    await t.tap(find.text('Təqvim'));
    await shot(t, '07_calendar');
    await t.tap(find.text('Hədəflər'));
    await shot(t, '08_goals');
    await t.tap(find.text('+1'));
    await t.pumpAndSettle();
    await t.tap(find.text('+1'));
    await shot(t, '09_share_goal');
    expect(find.byType(ShareScreen), findsOneWidget);
    await t.tap(find.byTooltip('Bağla'));
    await t.pumpAndSettle();
    await t.tap(find.text('Statistika'));
    await shot(t, '10_stats');
    await t.tap(find.text('Bu gün'));
    await t.pumpAndSettle();
    await t.tap(find.text('A'));
    await shot(t, '11_profile');
  });

  testWidgets('gün bitəndə paylaşım açılır', (t) async {
    reset(t);
    await fill();
    await t.pumpWidget(const GunumApp());
    await t.pumpAndSettle();
    for (final x in store.tasksOn(store.today).where((x) => !x.done)) {
      await store.toggleTask(x);
    }
    await store.toggleHabit(store.habits.values.first, store.today);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await shot(t, '12_share_day');
    expect(find.byType(ShareScreen), findsOneWidget);
    await t.tap(find.byTooltip('Bağla'));
    await shot(t, '13_today_full');
  });

  testWidgets('kiçik telefon, iri şrift, tünd rejim', (t) async {
    reset(t, w: 340, h: 640, text: 1.35);
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pumpWidget(const GunumApp());
    await shot(t, '14_small_welcome');
    await fill();
    await shot(t, '15_small_today');
    await t.tap(find.byKey(const Key('add')));
    await shot(t, '16_small_editor');
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await t.tap(find.text('Hədəflər'));
    await shot(t, '17_small_goals');
  });
}
