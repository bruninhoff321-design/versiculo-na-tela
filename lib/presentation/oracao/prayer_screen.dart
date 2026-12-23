import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/audio/narration_service.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/prayer/prayer_book.dart';
import '../shared/ui.dart';
import '../state/app_state.dart';

LinearGradient prayerGradient(bool morning) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: morning
          ? const [Color(0xFF27305E), Color(0xFF7A4A66), Color(0xFFC98256)]
          : const [Color(0xFF101A33), Color(0xFF232B57), Color(0xFF443A72)],
    );

/// Uma oração em tela cheia: o texto acompanha o áudio gravado. A do dia é
/// uma só; por necessidade, "Outra oração" traz sempre uma ainda não ouvida.
class PrayerScreen extends StatefulWidget {
  final bool morning;

  /// Necessidades escolhidas. Vazio = oração do dia.
  final List<String> themeIds;

  /// Abre direto nesta oração (guardadas).
  final String? prayerId;

  const PrayerScreen({
    super.key,
    required this.morning,
    this.themeIds = const [],
    this.prayerId,
  });

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  Prayer? _prayer;
  final _scroll = ScrollController();
  final _currentKey = GlobalKey();
  NarrationService get _narration => NarrationService.instance;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final id = widget.prayerId;
    _prayer = id != null
        ? app.prayers.byId(id)
        : widget.themeIds.isEmpty
            ? app.prayerOfDay(morning: widget.morning)
            : app.prayerForNeed(widget.themeIds);
    _prayer ??= app.prayerOfDay(morning: widget.morning);
    _narration.partIndex.addListener(_follow);
    _narration.onFinished = (finished) {
      if (!mounted || finished != _id) return;
      final themes = widget.themeIds;
      unawaited(app.learn(themes, 1));
      unawaited(app.registerActivity());
    };
  }

  @override
  void dispose() {
    _narration.onFinished = null;
    _narration.partIndex.removeListener(_follow);
    if ((_narration.speaking.value ?? _narration.loading.value ?? '')
        .startsWith('oracao:')) {
      unawaited(_narration.stop());
    }
    _scroll.dispose();
    super.dispose();
  }

  /// Mantém a frase que está sendo lida visível.
  void _follow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _currentKey.currentContext;
      if (!mounted || target == null) return;
      unawaited(Scrollable.ensureVisible(target,
          alignment: .35, duration: const Duration(milliseconds: 450)));
    });
  }

  Future<void> _another() async {
    final app = context.read<AppState>();
    final wasPlaying = _narration.speaking.value == _id;
    await _narration.stop();
    if (!mounted) return;
    setState(() =>
        _prayer = app.prayerForNeed(widget.themeIds, except: _prayer?.id));
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (wasPlaying && _prayer != null) {
      unawaited(_narration.togglePrayer(_prayer!));
    }
  }

  String get _id => 'oracao:${_prayer?.id}';

  @override
  Widget build(BuildContext context) {
    const light = Color(0xFFFFF4DC);
    final prayer = _prayer;
    if (prayer == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Oração')),
        body: const Center(child: Text('As orações não puderam ser abertas.')),
      );
    }
    final app = context.watch<AppState>();
    final scale = app.settings.readingTextSize.scale;
    final saved = app.savedPrayerIds.contains(prayer.id);
    final canChange = widget.themeIds.isNotEmpty && widget.prayerId == null;
    final kind = widget.themeIds.isNotEmpty
        ? themeName(widget.themeIds.first)
        : widget.morning
            ? 'Oração da manhã'
            : 'Oração da noite';

    return DecoratedBox(
      decoration: BoxDecoration(gradient: prayerGradient(widget.morning)),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: light,
          title: Text(kind,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600, color: light)),
          actions: [
            IconButton(
              tooltip: saved ? 'Tirar das guardadas' : 'Guardar oração',
              icon: Icon(saved
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded),
              onPressed: () => app.toggleSavedPrayer(prayer.id),
            ),
            IconButton(
              tooltip: 'Escolher a voz',
              icon: const Icon(Icons.record_voice_over_outlined),
              onPressed: () => showVoicePicker(context),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: ListenableBuilder(
          listenable: Listenable.merge(
              [_narration.speaking, _narration.loading, _narration.partIndex]),
          builder: (context, _) {
            final playing = _narration.speaking.value == _id;
            final loading = _narration.loading.value == _id;
            final part = playing ? _narration.partIndex.value : -1;
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(28, 20, 28, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(prayer.title,
                            style: const TextStyle(
                                color: light,
                                fontSize: 32,
                                height: 1.15,
                                letterSpacing: -.8,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 26),
                        for (var i = 0; i < prayer.sentences.length; i++)
                          Padding(
                            key: i == part ? _currentKey : null,
                            padding: const EdgeInsets.only(bottom: 14),
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 300),
                              style: TextStyle(
                                fontFamily: 'Manrope',
                                fontSize: 20 * scale,
                                height: 1.5,
                                fontWeight: FontWeight.w500,
                                color: part < 0 || i == part
                                    ? light
                                    : light.withOpacity(.55),
                              ),
                              child: Text(prayer.sentences[i]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Semantics(
                          button: true,
                          label: playing ? 'Parar oração' : 'Ouvir oração',
                          child: Material(
                            color: light,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _narration.togglePrayer(prayer),
                              child: SizedBox(
                                width: 76,
                                height: 76,
                                child: loading
                                    ? const Padding(
                                        padding: EdgeInsets.all(24),
                                        child: CircularProgressIndicator(
                                            strokeWidth: 3,
                                            color: Color(0xFF1C1830)),
                                      )
                                    : Icon(
                                        playing
                                            ? Icons.stop_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 44,
                                        color: const Color(0xFF1C1830)),
                              ),
                            ),
                          ),
                        ),
                        if (canChange) ...[
                          const SizedBox(width: 20),
                          Flexible(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: light,
                                  side: BorderSide(
                                      color: light.withOpacity(.4))),
                              onPressed: _another,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Outra oração'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
