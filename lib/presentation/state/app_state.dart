import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../data/ativacao/activation_service.dart';
import '../../data/audio/narration_service.dart';
import '../../data/conteudo/content_updates.dart';
import '../../data/local/app_local_store.dart';
import '../../data/notifications/notification_service.dart';
import '../../data/widget_bridge/native_scheduler.dart';
import '../../data/widget_bridge/lock_wallpaper_service.dart';
import '../../data/widget_bridge/widget_sync_service.dart';
import '../../domain/bible/bible_book.dart';
import '../../domain/models/comfort_words.dart';
import '../../domain/models/daily_verses.dart';
import '../../domain/cuidado/heart_profile.dart';
import '../../domain/cuidado/need_detector.dart';
import '../../domain/feed/feed_card.dart';
import '../../domain/prayer/prayer_book.dart';
import '../../domain/prayer/prayer_log.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/history_entry.dart';
import '../../domain/models/verse.dart';
import '../../domain/repositories/verse_repository.dart';
import '../../domain/feed/quiz_data.dart';
import '../../domain/usecases/pick_next_verse.dart';

/// Orquestrador central do app — é o único lugar que conhece todas as
/// camadas (dados locais, banco de versículos, widget nativo, notificações,
/// agendamento). As telas em presentation/ só leem daqui e chamam métodos daqui;
/// nenhuma tela acessa Hive, o widget nativo ou a loja diretamente.
class AppState extends ChangeNotifier {
  final VerseRepository verseRepository;
  final ThemeTaxonomyRepository taxonomyRepository;
  final AppLocalStore localStore;
  final WidgetSyncService widgetSync;
  final NotificationService notifications;
  final PickNextVerseUseCase pickNextVerse;
  final NativeWidgetScheduler scheduler;

  /// Carrega as palavras de conforto. Nos testes é trocado por um mapa fixo.
  final Future<ComfortWords> Function()? comfortLoader;

  /// Carrega as orações. Nos testes é trocado por uma lista fixa.
  final Future<PrayerBook> Function()? prayerLoader;

  /// Carrega os cartões da Palavra. Nos testes é trocado por uma lista fixa.
  final Future<FeedContent> Function()? feedLoader;

  /// Novidades pela internet. Nulo desliga (testes).
  final ContentUpdates? updates;

  /// Liberação do app para quem comprou na Cakto.
  final ActivationService activation;

  /// Carrega os versículos por tema. Nos testes é trocado por um mapa fixo.
  final Future<Map<String, List<String>>> Function()? themeVersesLoader;

  AppState({
    this.themeVersesLoader,
    this.comfortLoader,
    this.prayerLoader,
    this.feedLoader,
    this.updates,
    ActivationService? activation,
    required this.verseRepository,
    required this.taxonomyRepository,
    required this.localStore,
    required this.widgetSync,
    required this.notifications,
    NativeWidgetScheduler? scheduler,
    PickNextVerseUseCase? pickNextVerseUseCase,
  })  : activation = activation ?? ActivationService(),
        scheduler = scheduler ?? NativeWidgetScheduler(),
        pickNextVerse = pickNextVerseUseCase ?? PickNextVerseUseCase();

  bool _loading = true;
  bool get loading => _loading;

  List<Verse> _allVerses = [];
  Map<String, Verse> _byId = {};

  late AppSettings settings;
  Verse? currentVerse;
  List<HistoryEntry> history = [];
  Set<String> favoriteIds = {};
  Map<String, String> notes = {};
  List<String> prayerThemeIds = const [];
  bool lockWallpaperEnabled = false;

  // ---------------- Bíblia, ofensiva e tradição ----------------
  late BibleIndex bible;
  Map<String, int> highlights = {};
  Set<String> chaptersRead = {};
  String? lastRead;
  String? tradition; // "evangelico" | "catolico"
  int streak = 0;
  int bestStreak = 0;
  bool activeToday = false;
  Map<String, List<String>> themeVerseIds = {};
  ComfortWords comfort = const ComfortWords.empty();
  PrayerBook prayers = const PrayerBook.empty();

  bool get isCatholic => tradition == 'catolico';

  /// Livros que não aparecem para quem escolheu a tradição evangélica.
  Set<String> get hiddenBooks =>
      isCatholic ? const {} : BibleIndex.deuterocanonicalAbbrs;

  List<BibleBook> get visibleBooks =>
      bible.books.where((b) => !hiddenBooks.contains(b.abbr)).toList();

  Future<void> bootstrap() async {
    _allVerses = await verseRepository.loadAll();
    _byId = {for (final v in _allVerses) v.id: v};
    bible = BibleIndex.build(_allVerses);
    themeVerseIds = await (themeVersesLoader ?? _loadThemeVerses)();
    comfort = await (comfortLoader ?? _loadComfort)();
    prayers = await (prayerLoader ?? _loadPrayers)();
    feed = await (feedLoader ?? _loadFeed)();
    _readCare();
    final news = await updates?.saved();
    if (news != null) _applyNews(news);
    highlights = localStore.readHighlights();
    chaptersRead = localStore.readChaptersRead();
    lastRead = localStore.readLastRead();
    tradition = localStore.readTradition();
    bestStreak = localStore.readBestStreak();
    try {
      await activation.init();
    } catch (error) {
      debugPrint('Não foi possível ler a ativação: $error');
    }
    await _registerActivity();

    settings = localStore.readSettings();
    history = localStore.readHistory();
    favoriteIds = localStore.readFavoriteIds();
    notes = localStore.readNotes();
    prayerThemeIds = localStore.readPrayerThemeIds();

    final savedId = localStore.readCurrentVerseId();
    currentVerse = (savedId != null ? _byId[savedId] : null) ??
        _byId['sal.23.1'] ??
        (_allVerses.isNotEmpty ? _allVerses.first : null);

    if (currentVerse != null && history.isEmpty) {
      await _appendHistory(currentVerse!.id, HistorySource.widget);
    }

    _loading = false;
    notifyListeners();
    // Serviços nativos nunca impedem a abertura ou o uso offline do app.
    unawaited(_restoreWidgetVerseAndSync());
    unawaited(_loadLockWallpaperPreference());
    unawaited(_syncNotifications());
    unawaited(_runOptional(
        'agendamento do widget', () => scheduler.apply(settings.frequency)));
    unawaited(_refreshNews());
  }

  bool _widgetHasPhrase = false;
  Future<bool>? _widgetReady;
  Future<bool>? _notificationsReady;
  Future<void> _notificationSync = Future<void>.value();

  Future<bool> _runOptional(
      String service, Future<void> Function() action) async {
    try {
      await action().timeout(const Duration(seconds: 10));
      return true;
    } catch (error) {
      debugPrint('Não foi possível atualizar $service: $error');
      return false;
    }
  }

  Future<void> _restoreWidgetVerseAndSync() async {
    final initialVerseId = currentVerse?.id;
    try {
      final ready =
          await (_widgetReady ??= _runOptional('widget', widgetSync.init));
      if (ready) {
        final widgetId = await widgetSync
            .readCurrentVerseId()
            .timeout(const Duration(seconds: 10));
        _widgetHasPhrase = widgetId?.startsWith('f:') ?? false;
        final verse = widgetId == null ? null : _byId[widgetId];
        if (verse != null &&
            currentVerse?.id == initialVerseId &&
            verse.id != currentVerse?.id) {
          currentVerse = verse;
          await localStore.writeCurrentVerseId(verse.id);
          await _appendHistory(verse.id, HistorySource.widget);
          notifyListeners();
          unawaited(_syncNotifications());
        }
      }
    } catch (error) {
      debugPrint('Não foi possível ler o versículo do widget: $error');
    }
    await _syncWidget();
  }

  Future<void> _loadLockWallpaperPreference() async {
    try {
      lockWallpaperEnabled = await LockWallpaperService().isEnabled();
      notifyListeners();
    } catch (_) {
      // O papel de parede é um recurso opcional do Android.
    }
  }

  Future<void> setLockWallpaperEnabled(bool enabled) async {
    await LockWallpaperService().setEnabled(enabled);
    lockWallpaperEnabled = enabled;
    notifyListeners();
  }

  Future<void> _syncWidget() async {
    final ready =
        await (_widgetReady ??= _runOptional('widget', widgetSync.init));
    if (!ready) {
      _widgetReady = null;
      return;
    }
    final verse = currentVerse;
    if (verse == null) return;
    await _runOptional('widget', () async {
      // Uma frase escolhida pelo widget continua lá; só o versículo que a
      // pessoa escolheu no app substitui o texto.
      if (!_widgetHasPhrase) {
        await widgetSync.syncCurrentVerse(verse: verse, settings: settings);
      }
      await widgetSync.syncPreferences(settings: settings, needs: needs);
    });
  }

  Future<void> _syncNotifications() {
    _notificationSync = _notificationSync.then((_) => _applyNotifications());
    return _notificationSync;
  }

  Future<void> _applyNotifications() async {
    final ready = await (_notificationsReady ??=
        _runOptional('notificações', notifications.init));
    if (!ready) {
      _notificationsReady = null;
      return;
    }
    await _runOptional('notificações', () async {
      if (settings.dailyNotificationEnabled) {
        await notifications.scheduleDaily(settings.dailyNotificationTime);
      } else {
        await notifications.cancelDaily();
      }
      if (settings.prayerRemindersEnabled) {
        await notifications.schedulePrayerReminders();
      } else {
        await notifications.cancelPrayerReminders();
      }
      final verse = currentVerse;
      if (settings.lockScreenNotificationEnabled && verse != null) {
        final phrase =
            _widgetHasPhrase ? await widgetSync.readPhrase() : null;
        await notifications.showLockScreenVerse(
            phrase?.$1 ?? verse.text, phrase?.$2 ?? verse.reference);
      } else {
        await notifications.cancelLockScreenVerse();
      }
    });
  }

  Future<bool> setLockScreenNotificationEnabled(bool enabled) async {
    if (enabled && !await _prepareNotifications()) return false;
    await updateSettings(
        (s) => s.copyWith(lockScreenNotificationEnabled: enabled));
    return true;
  }

  Future<bool> setDailyNotificationEnabled(bool enabled) async {
    if (enabled && !await _prepareNotifications()) return false;
    await updateSettings((s) => s.copyWith(dailyNotificationEnabled: enabled));
    return true;
  }

  Future<bool> setPrayerRemindersEnabled(bool enabled) async {
    if (enabled && !await _prepareNotifications()) return false;
    await updateSettings((s) => s.copyWith(prayerRemindersEnabled: enabled));
    return true;
  }

  Future<bool> _prepareNotifications() async {
    final ready = await (_notificationsReady ??=
        _runOptional('notificações', notifications.init));
    if (!ready) {
      _notificationsReady = null;
      return false;
    }
    try {
      return await notifications.requestPermission();
    } catch (error) {
      debugPrint('Não foi possível pedir permissão de notificações: $error');
      return false;
    }
  }

  Verse? verseById(String id) => _byId[id];

  /// Favoritos como objetos Verse completos (seção 15 do briefing).
  List<Verse> favoritesAsVerses() {
    return favoriteIds.map((id) => _byId[id]).whereType<Verse>().toList();
  }

  /// Histórico como pares (versículo, registro), do mais recente para o
  /// mais antigo, já pronto para a tela de Histórico (seção 16).
  List<({Verse verse, HistoryEntry entry})> recentHistoryWithVerses(
      {int limit = 60}) {
    final reversed = history.reversed.take(limit);
    final result = <({Verse verse, HistoryEntry entry})>[];
    for (final entry in reversed) {
      final v = _byId[entry.verseId];
      if (v != null) result.add((verse: v, entry: entry));
    }
    return result;
  }

  bool get isFavoriteCurrent =>
      currentVerse != null && favoriteIds.contains(currentVerse!.id);

  // ---------------- Ações da Home ----------------

  /// Escolhe se a tela do celular mostra versículos, frases ou os dois.
  Future<void> setWidgetContent(WidgetContentKind kind) async {
    await updateSettings((s) => s.copyWith(widgetContent: kind));
    await _syncWidget();
    await changeWidgetNow();
  }

  /// Troca agora a palavra que está na tela do celular.
  Future<void> changeWidgetNow() async {
    await _runOptional('widget', () async {
      await scheduler.next();
      _widgetHasPhrase =
          (await widgetSync.readCurrentVerseId())?.startsWith('f:') ?? false;
    });
    unawaited(_syncNotifications());
  }

  Future<void> requestNewVerse() async {
    final next = pickNextVerse(
      allVerses: _allVerses,
      history: history,
      noRepeatCount: settings.noRepeat.count,
      currentVerseId: currentVerse?.id,
    );
    await _setCurrentVerse(next, HistorySource.manual);
  }

  Future<void> toggleFavorite(String verseId) async {
    if (!favoriteIds.contains(verseId)) {
      unawaited(learn([
        for (final e in themeVerseIds.entries)
          if (e.value.contains(verseId)) e.key,
      ], 1.5));
    }
    await localStore.toggleFavorite(verseId);
    favoriteIds = localStore.readFavoriteIds();
    notifyListeners();
  }

  Future<void> saveNote(String verseId, String text) async {
    await localStore.saveNote(verseId, text);
    notes = localStore.readNotes();
    notifyListeners();
  }

  Future<void> setPrayerThemes(Iterable<String> ids) async {
    prayerThemeIds = ids.toSet().toList();
    await localStore.writePrayerThemeIds(prayerThemeIds);
    notifyListeners();
  }

  Future<void> putOnWidget(Verse verse) async {
    await _setCurrentVerse(verse, HistorySource.manual, alreadyInHistory: true);
  }

  // ---------------- Configurações ----------------

  Future<void> updateSettings(AppSettings Function(AppSettings) update) async {
    final previousFrequency = settings.frequency;
    settings = update(settings);
    await localStore.writeSettings(settings);

    notifyListeners();
    if (settings.frequency != previousFrequency) {
      unawaited(_runOptional(
          'agendamento do widget', () => scheduler.apply(settings.frequency)));
    }
    unawaited(_syncNotifications());
    unawaited(_syncWidget());
  }

  Future<void> markOnboarded() async {
    await updateSettings((s) => s.copyWith(onboarded: true));
  }

  // ---------------- Ativação (compra na Cakto) ----------------

  bool get activated => activation.isActivated;

  Future<ActivationResult> activate(String email) async {
    final result = await activation.activate(email);
    if (result == ActivationResult.ok) notifyListeners();
    return result;
  }

  // ---------------- Bíblia ----------------

  Future<ComfortWords> _loadComfort() async {
    try {
      final raw =
          await rootBundle.loadString('assets/palavras_conforto.json');
      return ComfortWords.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ComfortWords.empty();
    }
  }

  Future<PrayerBook> _loadPrayers() async {
    try {
      final raw = await rootBundle.loadString('assets/oracoes.json');
      return PrayerBook.fromJson(jsonDecode(raw) as List<dynamic>);
    } catch (error) {
      debugPrint('Não foi possível carregar as orações: $error');
      return const PrayerBook.empty();
    }
  }

  // ---------------- Orações do dia, sem repetir ----------------

  PrayerLog prayerLog = PrayerLog();
  List<String> savedPrayerIds = const [];

  /// Oração de hoje. Fica a mesma o dia todo e só volta depois que todas as
  /// outras do período já foram usadas.
  Prayer? prayerOfDay({required bool morning}) {
    final (prayer, chosenNow) = prayerLog.forDay(
        prayers.daily(morning: morning),
        morning ? 'manha' : 'noite',
        PrayerLog.dayOf(DateTime.now()));
    if (chosenNow) unawaited(_savePrayerLog());
    return prayer;
  }

  /// Oração para uma necessidade: sempre a que a pessoa ainda não abriu.
  Prayer? prayerForNeed(Iterable<String> themes, {String? except}) {
    final prayer = prayerLog.forNeed(prayers.forThemes(themes), except: except);
    if (prayer != null) {
      prayerLog.opened[prayer.id] = DateTime.now().millisecondsSinceEpoch;
      unawaited(_savePrayerLog());
    }
    return prayer;
  }

  Future<void> _savePrayerLog() =>
      localStore.writeData('oracoes', prayerLog.toJson());

  Future<void> toggleSavedPrayer(String id) async {
    savedPrayerIds = savedPrayerIds.contains(id)
        ? [for (final p in savedPrayerIds) if (p != id) p]
        : [id, ...savedPrayerIds];
    await localStore.writeData('oracoesGuardadas', savedPrayerIds);
    notifyListeners();
  }

  // ---------------- Cuidado: o que a pessoa está vivendo ----------------

  HeartProfile heart = HeartProfile();

  /// Dia (AAAA-MM-DD) -> tema que a pessoa disse estar vivendo.
  Map<String, String> checkIns = {};

  /// Passos feitos hoje: palavra, respirar, oracao.
  Set<String> careDone = {};

  List<String> get needs => heart.top(DateTime.now());

  String? get checkInToday => checkIns[_dayKey(DateTime.now())];

  /// O que a pessoa disse no último dia (até 3 dias atrás), se ainda não
  /// contou como está hoje. Serve para perguntar se melhorou.
  String? get checkInToFollowUp {
    if (checkInToday != null) return null;
    final now = DateTime.now();
    for (var i = 1; i <= 3; i++) {
      final theme = checkIns[_dayKey(DateTime(now.year, now.month, now.day - i))];
      if (theme != null) return theme == 'gratidao' ? null : theme;
    }
    return null;
  }

  Future<void> checkIn(String theme) async {
    checkIns[_dayKey(DateTime.now())] = theme;
    if (checkIns.length > 90) {
      final old = checkIns.keys.toList()..sort();
      checkIns.remove(old.first);
    }
    careDone = {};
    heart.add(theme, 10, DateTime.now());
    await _saveCare();
    notifyListeners();
    unawaited(_syncWidget());
  }

  /// Abre de novo a pergunta "como está o seu coração hoje?".
  Future<void> clearCheckIn() async {
    checkIns.remove(_dayKey(DateTime.now()));
    await _saveCare();
    notifyListeners();
  }

  /// Resposta ao "como você está em relação a ontem?".
  Future<void> followUp(String theme, {required bool better}) async {
    if (better) {
      heart.relieve(theme);
      await checkIn('gratidao');
    } else {
      await checkIn(theme);
    }
  }

  /// Sinal do que toca a pessoa (gostou, ouviu até o fim, respondeu).
  Future<void> learn(Iterable<String> themes, double weight) async {
    if (themes.isEmpty) return;
    for (final t in themes.take(2)) {
      heart.add(t, weight, DateTime.now());
    }
    await _saveCare();
  }

  Future<void> setNeeds(Iterable<String> themes) async {
    heart.clear();
    for (final t in themes) {
      heart.add(t, 8, DateTime.now());
    }
    await _saveCare();
    notifyListeners();
  }

  Future<void> markCare(String step) async {
    if (!careDone.add(step)) return;
    await _saveCare();
    notifyListeners();
  }

  /// Lê o desabafo dentro do celular. O texto não é guardado.
  Future<NeedReading> readNeed(String text) async {
    final reading = NeedDetector.read(text);
    if (reading.themes.isNotEmpty) {
      await checkIn(reading.themes.first);
      await learn(reading.themes.skip(1), 5);
    }
    return reading;
  }

  void _readCare() {
    final raw = localStore.readData('cuidado');
    if (raw is Map) {
      try {
        heart = HeartProfile.fromJson(raw['sinais'] as List? ?? const []);
        checkIns = (raw['dias'] as Map? ?? const {}).cast<String, String>();
        if (raw['passosDia'] == _dayKey(DateTime.now())) {
          careDone = (raw['passos'] as List? ?? const []).cast<String>().toSet();
        }
      } catch (error) {
        debugPrint('Perfil ilegível: $error');
        heart = HeartProfile();
        checkIns = {};
      }
    }
    final prayersRaw = localStore.readData('oracoes');
    if (prayersRaw is Map<String, dynamic>) {
      try {
        prayerLog = PrayerLog.fromJson(prayersRaw);
      } catch (_) {
        prayerLog = PrayerLog();
      }
    }
    final saved = localStore.readData('oracoesGuardadas');
    if (saved is List) savedPrayerIds = saved.whereType<String>().toList();
    final liked = localStore.readData('curtidos');
    if (liked is List) likedCards = liked.whereType<String>().toSet();
    final seen = localStore.readData('vistos');
    if (seen is Map) {
      seen.forEach((k, v) {
        if (k is String && v is int) seenCards[k] = v;
      });
    }
  }

  Future<void> _saveCare() => localStore.writeData('cuidado', {
        'sinais': heart.toJson(),
        'dias': checkIns,
        'passosDia': _dayKey(DateTime.now()),
        'passos': careDone.toList(),
      });

  // ---------------- Palavra (cartões) ----------------

  FeedContent feed = const FeedContent.empty();

  /// Cartão -> dia (número) em que foi visto.
  final Map<String, int> seenCards = {};
  List<FeedCard> _todayCards = const [];
  String? _todayCardsDay;

  static int _dayNumber(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  FeedBuilder _feedBuilder() => FeedBuilder(
      content: feed,
      seen: seenCards,
      needs: needs,
      random: Random());

  /// A Palavra de hoje: um conjunto novo por dia, igual o dia inteiro.
  List<FeedCard> todayCards() {
    final day = _dayKey(DateTime.now());
    if (_todayCardsDay == day && _todayCards.isNotEmpty) return _todayCards;
    final saved = localStore.readData('palavraDeHoje');
    if (saved is Map && saved['dia'] == day) {
      final cards = [
        for (final id in (saved['ids'] as List).whereType<String>())
          if (_card(id) case final card?) card,
      ];
      if (cards.isNotEmpty) {
        _todayCardsDay = day;
        return _todayCards = cards;
      }
    }
    _todayCards = _feedBuilder().today();
    _todayCardsDay = day;
    _saveToday();
    return _todayCards;
  }

  FeedCard? _card(String id) => feed.byId(id);

  void _saveToday() => unawaited(localStore.writeData('palavraDeHoje', {
        'dia': _todayCardsDay,
        'ids': [for (final c in _todayCards) c.id],
      }));

  List<FeedCard> moreCards(Set<String> avoid) =>
      _feedBuilder().more(avoid: avoid);

  /// Depois que a pessoa responde uma pergunta, o que ainda não foi visto
  /// hoje passa a falar do que ela contou.
  List<FeedCard> answerQuestion(
      List<FeedCard> cards, int index, String theme) {
    heart.add(theme, 7, DateTime.now());
    unawaited(_saveCare());
    final builder = _feedBuilder();
    final used = {for (final c in cards) c.id};
    final out = [...cards];
    for (var i = index + 1; i < out.length; i++) {
      final old = out[i];
      if (old.kind == FeedKind.question || old.themes.contains(theme)) continue;
      final match = [
        for (final c in feed.byKind[old.kind] ?? const <FeedCard>[])
          if (c.themes.contains(theme) &&
              !used.contains(c.id) &&
              !seenCards.containsKey(c.id))
            c,
      ];
      if (match.isEmpty) continue;
      final card = match[builder.random.nextInt(match.length)];
      used.add(card.id);
      out[i] = card;
    }
    if (_todayCards.isNotEmpty && identical(cards, _todayCards)) {
      _todayCards = out;
      _saveToday();
    }
    return out;
  }

  /// Frases que a pessoa guardou com o "Amém".
  Set<String> likedCards = {};

  Future<void> toggleLikedCard(FeedCard card) async {
    if (!likedCards.remove(card.id)) {
      likedCards.add(card.id);
      unawaited(learn(card.themes, 1.5));
    }
    await localStore.writeData('curtidos', likedCards.toList());
    notifyListeners();
  }

  List<FeedCard> get likedPhrases => [
        for (final id in likedCards)
          if (feed.byId(id) case final card?) card,
      ];

  Future<void> markCardSeen(String id) async {
    seenCards[id] = _dayNumber(DateTime.now());
    await localStore.writeData('vistos', seenCards);
  }

  Future<FeedContent> _loadFeed() async {
    try {
      final raw = await rootBundle.loadString('assets/cartoes.json');
      final parsed = FeedContent.parse(jsonDecode(raw) as Map<String, dynamic>);
      return _completeFeed(parsed);
    } catch (error) {
      debugPrint('Não foi possível carregar a Palavra: $error');
      return const FeedContent.empty();
    }
  }

  /// Junta aos cartões o que vem de outros lugares do app.
  FeedContent _completeFeed(Map<FeedKind, List<FeedCard>> parsed) =>
      FeedContent({
        ...parsed,
        FeedKind.comfort: [
          for (final e in comfort.messages.entries)
            for (var i = 0; i < e.value.length; i++)
              FeedCard(
                  id: 'c:${e.key}.$i',
                  kind: FeedKind.comfort,
                  themes: [e.key],
                  text: e.value[i]),
        ],
        FeedKind.quiz: [
          for (var i = 0; i < kQuiz.length; i++)
            FeedCard(id: 'q:$i', kind: FeedKind.quiz),
        ],
        FeedKind.prayer: [
          for (final t in {for (final p in prayers.all) p.theme}.nonNulls)
            FeedCard(id: 'o:$t', kind: FeedKind.prayer, themes: [t]),
        ],
        FeedKind.breath: const [
          FeedCard(id: 'r:paz', kind: FeedKind.breath, themes: ['ansiedade', 'paz']),
          FeedCard(id: 'r:descanso', kind: FeedKind.breath, themes: ['cansaco']),
          FeedCard(id: 'r:coragem', kind: FeedKind.breath, themes: ['medo', 'forca']),
          FeedCard(id: 'r:consolo', kind: FeedKind.breath, themes: ['tristeza', 'luto']),
          FeedCard(id: 'r:gratidao', kind: FeedKind.breath, themes: ['gratidao']),
        ],
      });

  /// Junta o que foi publicado depois desta versão do app.
  void _applyNews(Map<String, dynamic> json) {
    try {
      final extra = PrayerBook.fromJson(json['oracoes'] as List? ?? const []);
      prayers = prayers.merge(extra);
      feed = feed.merge(FeedContent.parse(json));
    } catch (error) {
      debugPrint('Novidades inválidas: $error');
    }
  }

  Future<void> _refreshNews() async {
    final source = updates;
    if (source == null) return;
    try {
      final today = _dayNumber(DateTime.now());
      if (localStore.readData('novidadesDia') != today) {
        final json = await source.fetch();
        if (json != null) {
          _applyNews(json);
          await localStore.writeData('novidadesDia', today);
          notifyListeners();
        }
      }
      final keep = <Prayer>[
        for (final morning in const [true, false]) ...[
          if (prayerOfDay(morning: morning) case final p?) p,
          if (prayerLog.peek(prayers.daily(morning: morning),
                  morning ? 'manha' : 'noite')
              case final p?) p,
        ],
      ];
      await NarrationService.instance.prepareDailyPrayers(keep);
    } catch (error) {
      debugPrint('Orações do dia serão baixadas na hora de ouvir: $error');
    }
  }

  /// Posição do versículo dentro do capítulo (para recortar o áudio).
  int verseIndex(Verse verse) => bible
      .chapter(verse.bookAbbr, verse.chapter)
      .indexWhere((v) => v.id == verse.id);

  /// Mensagens de conforto de um tema (textos próprios do app).
  List<String> comfortMessages(String themeId) =>
      comfort.messages[themeId] ?? const [];

  /// Falas de Jesus ligadas a um tema.
  List<Verse> jesusWords(String themeId) => [
        for (final id in comfort.jesus[themeId] ?? const <String>[])
          if (_byId[id] != null) _byId[id]!,
      ];

  Future<Map<String, List<String>>> _loadThemeVerses() async {
    try {
      final raw = await rootBundle.loadString('assets/temas_versiculos.json');
      final temas = (jsonDecode(raw) as Map<String, dynamic>)['temas']
          as Map<String, dynamic>;
      return {
        for (final e in temas.entries)
          e.key: (e.value as List).whereType<String>().toList(),
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> setHighlight(String verseId, int? colorIndex) async {
    await localStore.setHighlight(verseId, colorIndex);
    highlights = localStore.readHighlights();
    notifyListeners();
  }

  Future<void> openChapter(String abbr, int chapter) async {
    lastRead = BibleIndex.keyFor(abbr, chapter);
    await localStore.writeLastRead(lastRead!);
    notifyListeners();
  }

  Future<void> markChapterRead(String abbr, int chapter) async {
    final key = BibleIndex.keyFor(abbr, chapter);
    if (chaptersRead.contains(key)) return;
    await localStore.markChapterRead(key);
    chaptersRead = localStore.readChaptersRead();
    await _registerActivity();
    notifyListeners();
  }

  List<Verse> searchBible(String query) =>
      bible.search(query, hiddenBooks: hiddenBooks);

  Future<void> setTradition(String value) async {
    tradition = value;
    await localStore.writeTradition(value);
    notifyListeners();
  }

  /// Versículos conhecidos de um tema ("Como você está?").
  List<Verse> versesForTheme(String themeId) => [
        for (final id in themeVerseIds[themeId] ?? const <String>[])
          if (_byId[id] != null) _byId[id]!,
      ];

  /// Versículo do dia: o mesmo para todo mundo no mesmo dia.
  Verse? get verseOfTheDay {
    final known = kDailyVerseIds.where(_byId.containsKey).toList();
    if (known.isEmpty) return currentVerse;
    final now = DateTime.now();
    final dayNumber =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch ~/
            Duration.millisecondsPerDay;
    return _byId[known[dayNumber % known.length]] ?? currentVerse;
  }

  // ---------------- Ofensiva ----------------

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Conta o dia de hoje e recalcula a ofensiva (dias seguidos).
  Future<void> registerActivity() async {
    await _registerActivity();
    notifyListeners();
  }

  Future<void> _registerActivity() async {
    try {
      final days = localStore.readActivityDays();
      final today = _dayKey(DateTime.now());
      if (!days.contains(today)) {
        days.add(today);
        await localStore.writeActivityDays(days);
      }
      final set = days.toSet();
      var count = 0;
      var cursor = DateTime.now();
      while (set.contains(_dayKey(cursor))) {
        count++;
        cursor = cursor.subtract(const Duration(days: 1));
      }
      streak = count;
      activeToday = true;
      if (streak > bestStreak) {
        bestStreak = streak;
        await localStore.writeBestStreak(bestStreak);
      }
    } catch (error) {
      debugPrint('Não foi possível atualizar a ofensiva: $error');
    }
  }

  // ---------------- Internos ----------------

  Future<void> _setCurrentVerse(
    Verse verse,
    HistorySource source, {
    bool alreadyInHistory = false,
  }) async {
    currentVerse = verse;
    _widgetHasPhrase = false;
    await localStore.writeCurrentVerseId(verse.id);
    if (!alreadyInHistory) {
      await _appendHistory(verse.id, source);
    }
    notifyListeners();
    unawaited(_syncWidget());
    unawaited(_syncNotifications());
  }

  Future<void> _appendHistory(String verseId, HistorySource source) async {
    final entry = HistoryEntry(
      verseId: verseId,
      timestamp: DateTime.now(),
      source: source,
    );
    await localStore.appendHistory(entry);
    history = localStore.readHistory();
  }
}
