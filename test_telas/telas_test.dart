// Fotografa as telas principais para conferir o visual.
// Rodar: flutter test --update-goldens test_telas/telas_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:versiculo_na_tela/core/theme/app_theme.dart';
import 'package:versiculo_na_tela/data/local/app_local_store.dart';
import 'package:versiculo_na_tela/data/notifications/notification_service.dart';
import 'package:versiculo_na_tela/data/repositories/theme_taxonomy_repository_impl.dart';
import 'package:versiculo_na_tela/data/repositories/verse_repository_impl.dart';
import 'package:versiculo_na_tela/data/widget_bridge/native_scheduler.dart';
import 'package:versiculo_na_tela/data/widget_bridge/widget_sync_service.dart';
import 'package:versiculo_na_tela/domain/models/app_settings.dart';
import 'package:versiculo_na_tela/domain/models/history_entry.dart';
import 'package:versiculo_na_tela/domain/models/situation.dart';
import 'package:versiculo_na_tela/domain/models/verse.dart';
import 'package:versiculo_na_tela/presentation/biblia/chapter_reader_screen.dart';
import 'package:versiculo_na_tela/presentation/cuidado/desabafo_screen.dart';
import 'package:versiculo_na_tela/presentation/feed/feed_screen.dart';
import 'package:versiculo_na_tela/presentation/oracao/prayer_screen.dart';
import 'package:versiculo_na_tela/presentation/shared/app_shell.dart';
import 'package:versiculo_na_tela/presentation/sos/breathing_screen.dart';
import 'package:versiculo_na_tela/presentation/state/app_state.dart';
import 'package:versiculo_na_tela/presentation/temas/theme_verses_screen.dart';

class _Store extends AppLocalStore {
  String paper = 'escuro';
  AppSettings saved = const AppSettings();
  @override
  AppSettings readSettings() => saved;
  @override
  Future<void> writeSettings(AppSettings settings) async => saved = settings;
  @override
  List<HistoryEntry> readHistory() => [];
  @override
  Future<void> appendHistory(HistoryEntry entry) async {}
  @override
  Set<String> readFavoriteIds() => {'sal.23.4'};
  @override
  Map<String, String> readNotes() => {};
  @override
  String? readCurrentVerseId() => null;
  @override
  Future<void> writeCurrentVerseId(String verseId) async {}
  @override
  List<String> readPrayerThemeIds() => [];
  @override
  List<String> readActivityDays() => [];
  @override
  Future<void> writeActivityDays(List<String> value) async {}
  @override
  int readBestStreak() => 12;
  @override
  Future<void> writeBestStreak(int value) async {}
  @override
  Map<String, int> readHighlights() => {'sal.23.2': 0};
  @override
  String? readLastRead() => 'sal.23';
  @override
  Future<void> writeLastRead(String value) async {}
  @override
  Set<String> readChaptersRead() => {'gen.1', 'gen.2', 'rut.1', 'rut.2', 'rut.3', 'rut.4'};
  @override
  Future<void> markChapterRead(String key) async {}
  @override
  String? readTradition() => 'evangelico';
  @override
  String readPaper() => paper;
}

class _Widget extends WidgetSyncService {
  @override
  Future<void> syncPreferences(
      {required AppSettings settings, List<String> needs = const []}) async {}
  @override
  Future<void> init() async {}
  @override
  Future<String?> readCurrentVerseId() async => null;
  @override
  Future<void> syncCurrentVerse(
      {required Verse verse, required AppSettings settings}) async {}
}

class _Notifications extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<void> cancelDaily() async {}
  @override
  Future<void> cancelPrayerReminders() async {}
  @override
  Future<void> cancelLockScreenVerse() async {}
}

class _Scheduler extends NativeWidgetScheduler {
  @override
  Future<void> apply(UpdateFrequency frequency) async {}
}

Future<void> _loadFonts() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  late AppState app;
  final store = _Store();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
    app = AppState(
      verseRepository: AssetVerseRepository(),
      taxonomyRepository: AssetThemeTaxonomyRepository(),
      localStore: store,
      widgetSync: _Widget(),
      notifications: _Notifications(),
      scheduler: _Scheduler(),
    );
    await app.bootstrap();
  });

  Future<void> shot(WidgetTester tester, String name, Widget screen,
      {Future<void> Function()? before,
      double textScale = 1,
      Size size = const Size(780, 1688)}) async {
    rootBundle.evict('assets/respire.json');
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: screen,
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    if (before != null) {
      await before();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 1));
    }
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('fotos/$name.png'));
  }

  for (final (i, name) in const [
    (0, 'hoje'), (1, 'biblia'), (2, 'palavra'), (3, 'orar'), (4, 'mais') //
  ]) {
    testWidgets(name, (tester) => shot(tester, name, const AppShell(),
            before: () async {
          await tester.tap(find.byType(NavigationDestination).at(i));
        }));
  }
  testWidgets('hoje rolada', (t) => shot(t, 'hoje_2', const AppShell(),
      before: () => t.drag(find.byType(ListView).first, const Offset(0, -600))));
  testWidgets('hoje letra grande',
      (t) => shot(t, 'hoje_grande', const AppShell(), textScale: 1.4));
  testWidgets('leitor', (t) => shot(t, 'leitor',
      const ChapterReaderScreen(abbr: 'sal', chapter: 23)));
  testWidgets('leitor sepia', (t) async {
    store.paper = 'sepia';
    await shot(t, 'leitor_sepia',
        const ChapterReaderScreen(abbr: 'joa', chapter: 3, highlightVerse: 16));
    store.paper = 'escuro';
  });
  testWidgets('oracao', (t) =>
      shot(t, 'oracao', const PrayerScreen(morning: true)));
  for (final (name, at, scale) in const [
    ('respire_inicio', 3.0, 1.0),
    ('respire_inspire', 11.5, 1.0),
    ('respire_solte', 16.0, 1.0),
    ('respire_grande', 3.0, 1.6),
    ('respire_fim', 999.0, 1.0),
    ('respire_fim_grande', 999.0, 1.6),
  ]) {
    testWidgets(name, (t) => shot(t, name,
        BreathingScreen(sessionId: 'consolo', frozenAt: at), textScale: scale,
        before: () async {}));
  }
  testWidgets('respire pequeno', (t) => shot(t, 'respire_pequeno',
      const BreathingScreen(sessionId: 'consolo', frozenAt: 3),
      size: const Size(640, 1136), before: () async {}));
  for (final (name, id, scale) in const [
    ('palavra_verso', 'v:sal.46.5', 1.0),
    ('palavra_verso_grande', 'v:isa.41.10', 1.4),
    ('palavra_frase', 'f:20', 1.0),
    ('palavra_conforto', 'c:tristeza.1', 1.0),
    ('palavra_ato', 'a:10', 1.0),
    ('palavra_pergunta', 'p:0', 1.0),
    ('palavra_quiz', 'q:3', 1.0),
    ('palavra_oracao', 'o:medo', 1.0),
  ]) {
    testWidgets(name, (t) => shot(t, name,
        Scaffold(body: FeedScreen(only: [app.feed.byId(id)!, app.feed.byId('f:1')!, app.feed.byId('f:2')!])),
        textScale: scale));
  }
  testWidgets('desabafo', (t) => shot(t, 'desabafo',
      const DesabafoScreen(initialText: 'Estou sem dinheiro, com as contas atrasadas, e não consigo dormir de preocupação'),
      before: () async {
        await t.tap(find.text('Receber uma palavra'));
      }));
  testWidgets('hoje cuidado', (t) async {
    await app.checkIn('medo');
    await shot(t, 'hoje_cuidado', const AppShell());
  });
  testWidgets('hoje volta', (t) async {
    final d = DateTime.now().subtract(const Duration(days: 1));
    app.checkIns = {'${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}': 'medo'};
    await shot(t, 'hoje_volta', const AppShell());
    app.checkIns = {};
  });
  testWidgets('tema', (t) => shot(t, 'tema', ThemeVersesScreen(
      situation: kSituations
          .firstWhere((s) => s.themeIds.contains('ansiedade')))));
}
