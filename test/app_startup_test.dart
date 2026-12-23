import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:versiculo_na_tela/domain/models/comfort_words.dart';
import 'package:provider/provider.dart';
import 'package:versiculo_na_tela/data/local/app_local_store.dart';
import 'package:versiculo_na_tela/data/notifications/notification_service.dart';
import 'package:versiculo_na_tela/data/widget_bridge/native_scheduler.dart';
import 'package:versiculo_na_tela/data/widget_bridge/widget_sync_service.dart';
import 'package:versiculo_na_tela/domain/models/app_settings.dart';
import 'package:versiculo_na_tela/domain/models/history_entry.dart';
import 'package:versiculo_na_tela/domain/feed/feed_card.dart';
import 'package:versiculo_na_tela/domain/prayer/prayer_book.dart';
import 'package:versiculo_na_tela/domain/models/verse.dart';
import 'package:versiculo_na_tela/domain/repositories/verse_repository.dart';
import 'package:versiculo_na_tela/presentation/ajustes/ajustes_screen.dart';
import 'package:versiculo_na_tela/presentation/state/app_state.dart';

final _verse = Verse(
  id: 'v1',
  book: 'Salmos',
  bookAbbr: 'sl',
  chapter: 23,
  verseNumber: 1,
  text: 'O Senhor é meu pastor.',
  translationId: 'teste',
  themes: const [],
  keywords: const [],
);

class _Verses implements VerseRepository {
  @override
  Future<List<Verse>> loadAll() async => [_verse];
}

class _Taxonomy implements ThemeTaxonomyRepository {
  @override
  Future<Map<String, List<String>>> loadSynonyms() async => {};
}

class _Store extends AppLocalStore {
  AppSettings saved = const AppSettings();
  final entries = <HistoryEntry>[];
  final notes = <String, String>{};
  List<String> prayerThemes = const [];
  @override
  AppSettings readSettings() => saved;
  @override
  Future<void> writeSettings(AppSettings settings) async {
    saved = settings;
  }

  @override
  List<HistoryEntry> readHistory() => List.of(entries);
  @override
  Set<String> readFavoriteIds() => {};
  @override
  Map<String, String> readNotes() => Map.of(notes);
  @override
  Future<void> saveNote(String verseId, String note) async {
    if (note.trim().isEmpty) {
      notes.remove(verseId);
    } else {
      notes[verseId] = note.trim();
    }
  }

  @override
  String? readCurrentVerseId() => null;
  @override
  Future<void> writeCurrentVerseId(String verseId) async {}
  @override
  List<String> readPrayerThemeIds() => List.of(prayerThemes);
  @override
  Future<void> writePrayerThemeIds(Iterable<String> ids) async {
    prayerThemes = ids.toSet().toList()..sort();
  }
  @override
  Future<void> appendHistory(HistoryEntry entry) async {
    entries.add(entry);
  }

  List<String> days = [];
  @override
  List<String> readActivityDays() => List.of(days);
  @override
  Future<void> writeActivityDays(List<String> value) async {
    days = List.of(value);
  }

  @override
  int readBestStreak() => 0;
  @override
  Future<void> writeBestStreak(int value) async {}
  @override
  Map<String, int> readHighlights() => {};
  @override
  Future<void> setHighlight(String verseId, int? colorIndex) async {}
  @override
  String? readLastRead() => null;
  @override
  Future<void> writeLastRead(String value) async {}
  @override
  Set<String> readChaptersRead() => {};
  @override
  Future<void> markChapterRead(String key) async {}
  @override
  String? readTradition() => null;
  @override
  Future<void> writeTradition(String value) async {}
}

class _Widget extends WidgetSyncService {
  @override
  Future<void> syncPreferences(
      {required AppSettings settings, List<String> needs = const []}) async {}
  final Future<void> Function() initialize;
  _Widget(this.initialize);
  int syncs = 0;
  @override
  Future<void> init() => initialize();
  @override
  Future<String?> readCurrentVerseId() async => null;
  @override
  Future<void> syncCurrentVerse(
      {required Verse verse, required AppSettings settings}) async {
    syncs++;
  }
}

class _Notifications extends NotificationService {
  final Future<void> Function() initialize;
  _Notifications(this.initialize);
  int scheduled = 0;
  int cancelled = 0;
  bool permissionGranted = true;
  int permissionRequests = 0;
  @override
  Future<void> init() => initialize();
  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permissionGranted;
  }

  @override
  Future<void> scheduleDaily(String timeOfDay) async {
    scheduled++;
  }

  @override
  Future<void> cancelDaily() async {
    cancelled++;
  }

  @override
  Future<void> schedulePrayerReminders() async {}

  @override
  Future<void> cancelPrayerReminders() async {}

  @override
  Future<void> showLockScreenVerse(String text, String reference) async {}
  @override
  Future<void> cancelLockScreenVerse() async {}
}

class _Scheduler extends NativeWidgetScheduler {
  final Future<void> Function() schedule;
  _Scheduler(this.schedule);
  @override
  Future<void> apply(UpdateFrequency frequency) => schedule();
}

AppState _app(_Store store, _Widget widget, _Notifications notifications,
        _Scheduler scheduler) =>
    AppState(
      verseRepository: _Verses(),
      taxonomyRepository: _Taxonomy(),
      localStore: store,
      widgetSync: widget,
      notifications: notifications,
      scheduler: scheduler,
      themeVersesLoader: () async => const {},
      comfortLoader: () async => const ComfortWords.empty(),
      prayerLoader: () async => const PrayerBook.empty(),
      feedLoader: () async => const FeedContent.empty(),
    );

void main() {
  test('lembrete só liga com permissão e mantém a escolha salva', () async {
    final store = _Store();
    final notifications = _Notifications(() async {})
      ..permissionGranted = false;
    final app = _app(
        store, _Widget(() async {}), notifications, _Scheduler(() async {}));
    await app.bootstrap();
    expect(await app.setDailyNotificationEnabled(true), isFalse);
    expect(app.settings.dailyNotificationEnabled, isFalse);
    expect(store.saved.dailyNotificationEnabled, isFalse);

    notifications.permissionGranted = true;
    expect(await app.setDailyNotificationEnabled(true), isTrue);
    expect(store.saved.dailyNotificationEnabled, isTrue);
    expect(notifications.permissionRequests, 2);
    expect(await app.setDailyNotificationEnabled(false), isTrue);
    expect(store.saved.dailyNotificationEnabled, isFalse);
    app.dispose();
  });

  test('oração começa desligada e só liga após permissão', () async {
    final store = _Store();
    final notifications = _Notifications(() async {})
      ..permissionGranted = false;
    final app = _app(
        store, _Widget(() async {}), notifications, _Scheduler(() async {}));
    await app.bootstrap();
    expect(app.settings.prayerRemindersEnabled, isFalse);
    expect(await app.setPrayerRemindersEnabled(true), isFalse);
    expect(store.saved.prayerRemindersEnabled, isFalse);
    notifications.permissionGranted = true;
    expect(await app.setPrayerRemindersEnabled(true), isTrue);
    expect(store.saved.prayerRemindersEnabled, isTrue);
    await app.setPrayerRemindersEnabled(false);
    expect(store.saved.prayerRemindersEnabled, isFalse);
    app.dispose();
  });

  test('preferência de leitura maior permanece entre aberturas', () async {
    final store = _Store();
    final first = _app(store, _Widget(() async {}), _Notifications(() async {}),
        _Scheduler(() async {}));
    await first.bootstrap();
    await first.updateSettings(
        (s) => s.copyWith(readingTextSize: ReadingTextSize.extraLarge));
    first.dispose();

    final reopened = _app(store, _Widget(() async {}),
        _Notifications(() async {}), _Scheduler(() async {}));
    await reopened.bootstrap();
    expect(reopened.settings.readingTextSize, ReadingTextSize.extraLarge);
    reopened.dispose();
  });

  test('tema de oração permanece entre aberturas e pode voltar a variar', () async {
    final store = _Store();
    final first = _app(store, _Widget(() async {}), _Notifications(() async {}),
        _Scheduler(() async {}));
    await first.bootstrap();
    await first.setPrayerThemes(const ['luto']);
    first.dispose();

    final reopened = _app(store, _Widget(() async {}),
        _Notifications(() async {}), _Scheduler(() async {}));
    await reopened.bootstrap();
    expect(reopened.prayerThemeIds, ['luto']);
    await reopened.setPrayerThemes(const []);
    expect(store.prayerThemes, isEmpty);
    reopened.dispose();
  });

  test('lembrete começa desligado e reflexões ficam salvas por versículo',
      () async {
    final store = _Store();
    final notifications = _Notifications(() async {});
    final app = _app(
        store, _Widget(() async {}), notifications, _Scheduler(() async {}));
    await app.bootstrap();
    await Future<void>.delayed(Duration.zero);
    expect(app.settings.dailyNotificationEnabled, isFalse);
    expect(notifications.scheduled, 0);
    await app.saveNote(_verse.id, 'Uma palavra para hoje');
    expect(store.notes[_verse.id], 'Uma palavra para hoje');
    expect(app.notes[_verse.id], 'Uma palavra para hoje');
    await app.saveNote(_verse.id, '  ');
    expect(app.notes.containsKey(_verse.id), isFalse);
    app.dispose();
  });

  test('abre e conclui onboarding enquanto serviços nativos estão pendentes',
      () async {
    final pending = Completer<void>();
    final store = _Store();
    final app = _app(store, _Widget(() => pending.future),
        _Notifications(() => pending.future), _Scheduler(() => pending.future));
    try {
      await app.bootstrap().timeout(const Duration(seconds: 1));
      expect(app.loading, isFalse);
      expect(app.currentVerse, _verse);
      await app.markOnboarded().timeout(const Duration(seconds: 1));
      expect(store.saved.onboarded, isTrue);
      await app.putOnWidget(_verse).timeout(const Duration(seconds: 1));
    } finally {
      pending.complete();
      await Future<void>.delayed(Duration.zero);
      app.dispose();
    }
  });

  test('falhas das notificações e agendamento não impedem o widget ou o app',
      () async {
    Future<void> fail() async => throw StateError('Serviço indisponível');
    final widget = _Widget(() async {});
    final app = _app(_Store(), widget, _Notifications(fail), _Scheduler(fail));
    await app.bootstrap();
    await Future<void>.delayed(Duration.zero);
    expect(app.loading, isFalse);
    expect(widget.syncs, 1);
    await app.markOnboarded();
    await Future<void>.delayed(Duration.zero);
    expect(app.settings.onboarded, isTrue);
    app.dispose();
  });

  testWidgets('serviços sem resposta expiram sem bloquear o aplicativo',
      (tester) async {
    final pending = Completer<void>();
    final app = _app(_Store(), _Widget(() => pending.future),
        _Notifications(() => pending.future), _Scheduler(() => pending.future));
    final boot = app.bootstrap();
    await tester.pump();
    await boot;
    expect(app.loading, isFalse);
    await tester.pump(const Duration(seconds: 11));
    expect(app.loading, isFalse);
    expect(tester.takeException(), isNull);
    pending.complete();
    await tester.pump();
    app.dispose();
  });

  testWidgets('widget Android informa fundo transparente e não oferece compra',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = _app(_Store(), _Widget(() async {}),
        _Notifications(() async {}), _Scheduler(() async {}));
    final boot = app.bootstrap();
    await tester.pump();
    await boot;
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: app,
      child: const MaterialApp(home: Scaffold(body: AjustesScreen())),
    ));
    await tester.tap(find.text('Palavra na tela do celular'));
    await tester.pumpAndSettle();
    expect(find.text('Transparente'), findsOneWidget);
    expect(find.text('Frases'), findsOneWidget);
    expect(find.text('Papel'), findsNothing);
    expect(find.text('Comprar Premium'), findsNothing);
    expect(find.text('Restaurar compra'), findsNothing);
    expect(find.byIcon(Icons.lock), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    app.dispose();
  });
}
