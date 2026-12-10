import 'dart:async' show unawaited;

import 'package:flutter/material.dart';

import '../../data/audio/music_service.dart';
import '../../data/audio/speech_service.dart';
import '../../domain/prayer/prayer_composer.dart';

/// Oração do dia (ou por necessidade): o texto aparece na tela e é lido ao
/// vivo pela voz do celular, com música instrumental suave ao fundo.
class PrayerScreen extends StatefulWidget {
  final bool morning;
  final List<String> themeIds;
  final String? verseReference;

  const PrayerScreen({
    super.key,
    required this.morning,
    this.themeIds = const [],
    this.verseReference,
  });

  @override
  State<PrayerScreen> createState() => _PrayerScreenState();
}

class _PrayerScreenState extends State<PrayerScreen> {
  static const _composer = PrayerComposer();
  late final String _text;
  late final String _id;
  late final List<String> _sentences;
  bool _withMusic = true;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final today = DateTime.now();
    _text = _composer.compose(
      day: today,
      morning: widget.morning,
      themeIds: widget.themeIds,
      verseReference: widget.verseReference,
    );
    _id = 'oracao:${_composer.idFor(
      day: today,
      morning: widget.morning,
      themeIds: widget.themeIds,
      verseReference: widget.verseReference,
    )}';
    _sentences = SpeechService.sentences(_text);
    SpeechService.instance.speaking.addListener(_onSpeaking);
  }

  @override
  void dispose() {
    SpeechService.instance.speaking.removeListener(_onSpeaking);
    if (SpeechService.instance.speaking.value == _id) {
      unawaited(SpeechService.instance.stop());
    }
    if (_started) unawaited(MusicService.instance.stop());
    super.dispose();
  }

  /// Quando a leitura termina, a música vai baixando e para.
  void _onSpeaking() {
    if (_started && SpeechService.instance.speaking.value != _id) {
      _started = false;
      unawaited(_fadeOutMusic());
    }
  }

  Future<void> _fadeOutMusic() async {
    for (var v = 0.25; v > 0; v -= 0.05) {
      await MusicService.instance.setVolume(v);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    await MusicService.instance.stop();
  }

  Future<void> _toggle() async {
    final speech = SpeechService.instance;
    if (speech.speaking.value == _id) {
      await speech.stop();
      return;
    }
    if (_withMusic) {
      await MusicService.instance.play(
        widget.morning ? 'amanhecer' : 'presenca',
        volume: 0.25,
      );
    }
    _started = true;
    unawaited(speech.toggleParts(_id, _sentences));
    // Dá tempo de saber se o celular tem voz em português.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    if (speech.hasPortugueseVoice == false) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        duration: Duration(seconds: 8),
        content: Text(
            'Seu celular não tem a voz em português instalada. Vá em '
            'Configurações > Acessibilidade > Saída de texto em voz e '
            'baixe "Português (Brasil)".'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final gold = Theme.of(context).colorScheme.primary;
    final title = widget.themeIds.isNotEmpty
        ? 'Oração: ${_composer.labelFor(widget.themeIds.first) ?? 'para você'}'
        : widget.morning
            ? 'Oração da manhã'
            : 'Oração da noite';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ValueListenableBuilder<String?>(
          valueListenable: SpeechService.instance.speaking,
          builder: (context, speaking, _) {
            final playing = speaking == _id;
            return Column(
              children: [
                Expanded(
                  child: ValueListenableBuilder<int>(
                    valueListenable: SpeechService.instance.partIndex,
                    builder: (context, part, _) => ListView(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                      children: [
                        Icon(
                            widget.morning
                                ? Icons.wb_twilight_rounded
                                : Icons.nightlight_round,
                            color: gold,
                            size: 40),
                        const SizedBox(height: 12),
                        Text(
                          widget.morning
                              ? 'Comece o dia com Deus'
                              : 'Termine o dia em paz',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 20),
                        Text.rich(
                          TextSpan(children: [
                            for (var i = 0; i < _sentences.length; i++)
                              TextSpan(
                                text: '${_sentences[i]} ',
                                style: TextStyle(
                                  color: playing && i == part ? gold : null,
                                  fontWeight: playing && i == part
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                                ),
                              ),
                          ]),
                          style: const TextStyle(fontSize: 19, height: 1.75),
                        ),
                        const SizedBox(height: 12),
                        Text('Amém.',
                            style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: gold)),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                        top: BorderSide(color: Theme.of(context).dividerColor)),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.music_note_rounded),
                        title: const Text('Música suave ao fundo'),
                        value: _withMusic,
                        onChanged: playing
                            ? null
                            : (v) => setState(() => _withMusic = v),
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton.icon(
                          onPressed: _toggle,
                          icon: Icon(playing
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded),
                          label: Text(
                            playing ? 'Parar oração' : 'Ouvir oração',
                            style: const TextStyle(fontSize: 17),
                          ),
                        ),
                      ),
                    ],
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
