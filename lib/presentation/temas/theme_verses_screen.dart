import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/audio/speech_service.dart';
import '../../domain/models/situation.dart';
import '../../domain/models/verse.dart';
import '../oracao/prayer_screen.dart';
import '../shared/share_image.dart';
import '../shared/verse_actions.dart';
import '../sos/breathing_screen.dart';
import '../state/app_state.dart';

/// "Como você está?" → uma palavra de conforto, o que Jesus disse sobre
/// isso, uma oração e versículos para este momento.
class ThemeVersesScreen extends StatefulWidget {
  final Situation situation;
  const ThemeVersesScreen({super.key, required this.situation});

  @override
  State<ThemeVersesScreen> createState() => _ThemeVersesScreenState();
}

class _ThemeVersesScreenState extends State<ThemeVersesScreen> {
  int _message = Random().nextInt(1000);

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final gold = Theme.of(context).colorScheme.primary;
    final themes = widget.situation.themeIds;
    final messages = [for (final t in themes) ...app.comfortMessages(t)];
    final jesus = [for (final t in themes) ...app.jesusWords(t)];
    final verses = [for (final t in themes) ...app.versesForTheme(t)]
        .where((v) => !jesus.any((j) => j.id == v.id))
        .toList();
    final hour = DateTime.now().hour;
    final anxious = themes
        .any((t) => t == 'ansiedade' || t == 'medo' || t == 'fase_dificil');
    final message =
        messages.isEmpty ? null : messages[_message % messages.length];

    return Scaffold(
      appBar: AppBar(
          title: Text('${widget.situation.emoji} ${widget.situation.label}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (message != null)
            _ComfortCard(
              message: message,
              onNext: messages.length < 2
                  ? null
                  : () => setState(() => _message++),
            ),
          const SizedBox(height: 14),
          FilledButton.icon(
            style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52)),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => PrayerScreen(
                morning: hour >= 3 && hour < 15,
                themeIds: themes,
              ),
            )),
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Ouvir uma oração por isso'),
          ),
          if (anxious) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const BreathingScreen())),
              icon: const Icon(Icons.spa_rounded),
              label: const Text('Respirar com Deus (1 minuto)'),
            ),
          ],
          if (jesus.isNotEmpty) ...[
            const SizedBox(height: 26),
            _SectionTitle('Jesus disse', color: gold),
            for (final v in jesus) _VerseCard(verse: v, highlight: true),
          ],
          if (verses.isNotEmpty) ...[
            const SizedBox(height: 22),
            _SectionTitle('Palavra de Deus para você', color: gold),
            for (final v in verses) _VerseCard(verse: v),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final Color color;
  const _SectionTitle(this.text, {required this.color});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 4),
        child: Text(text.toUpperCase(),
            style: TextStyle(
                color: color,
                fontSize: 13,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w800)),
      );
}

class _ComfortCard extends StatelessWidget {
  final String message;
  final VoidCallback? onNext;
  const _ComfortCard({required this.message, required this.onNext});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 22, 14, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2360), Color(0xFF7A3E6B), Color(0xFFC9714E)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('UMA PALAVRA PARA O SEU CORAÇÃO',
              style: TextStyle(
                  color: Color(0xFFFFE6A3),
                  fontSize: 12,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: Text(
              message,
              key: ValueKey(message),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  height: 1.45,
                  fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              ValueListenableBuilder<String?>(
                valueListenable: SpeechService.instance.speaking,
                builder: (_, speaking, __) => IconButton(
                  color: Colors.white,
                  tooltip: 'Ouvir',
                  icon: Icon(speaking == 'conforto'
                      ? Icons.stop_rounded
                      : Icons.volume_up_rounded),
                  onPressed: () =>
                      SpeechService.instance.toggle('conforto', message),
                ),
              ),
              IconButton(
                color: Colors.white,
                tooltip: 'Compartilhar no status',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: () => shareVerseAsImage(
                    context: context,
                    text: message,
                    reference: 'Palavra de conforto'),
              ),
              const Spacer(),
              if (onNext != null)
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: onNext,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Outra palavra'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VerseCard extends StatelessWidget {
  final Verse verse;
  final bool highlight;
  const _VerseCard({required this.verse, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final gold = Theme.of(context).colorScheme.primary;
    final v = verse;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: highlight
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: gold.withOpacity(.5)),
            )
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => showVerseActions(context, v),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(v.text,
                  style: const TextStyle(
                      fontSize: 18, height: 1.55, fontWeight: FontWeight.w500)),
              Row(
                children: [
                  Expanded(
                    child: Text(v.reference,
                        style: TextStyle(
                            color: gold, fontWeight: FontWeight.w800)),
                  ),
                  ValueListenableBuilder<String?>(
                    valueListenable: SpeechService.instance.speaking,
                    builder: (_, speaking, __) => IconButton(
                      icon: Icon(speaking == v.id
                          ? Icons.stop_rounded
                          : Icons.volume_up_rounded),
                      onPressed: () => SpeechService.instance
                          .toggle(v.id, '${v.text}. ${v.reference}.'),
                    ),
                  ),
                  IconButton(
                    icon: Icon(app.favoriteIds.contains(v.id)
                        ? Icons.favorite
                        : Icons.favorite_border),
                    onPressed: () => app.toggleFavorite(v.id),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
