import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/audio/narration_service.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/situation.dart';
import '../../domain/prayer/prayer_book.dart';
import '../biblia/chapter_reader_screen.dart';
import '../oracao/prayer_screen.dart';
import '../shared/share_image.dart';
import '../shared/ui.dart';
import '../shared/verse_actions.dart';
import '../sos/breathing_screen.dart';
import '../state/app_state.dart';
import '../temas/theme_verses_screen.dart';

/// "Hoje": oração do momento, versículo do dia, leitura em andamento e
/// "Como você está?".
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const _moods = [
    'ansiedade', 'tristeza', 'medo', 'cansaco', 'paz', 'forca', //
    'dinheiro', 'familia', 'solidao', 'luto', 'esperanca', 'gratidao',
  ];

  static String _date(DateTime d) {
    const days = [
      'Segunda-feira', 'Terça-feira', 'Quarta-feira', 'Quinta-feira', //
      'Sexta-feira', 'Sábado', 'Domingo',
    ];
    const months = [
      'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', //
      'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
    ];
    return '${days[d.weekday - 1]}, ${d.day} de ${months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final gold = Theme.of(context).colorScheme.primary;
    final now = DateTime.now();
    final morning = now.hour >= 3 && now.hour < 15;
    final greeting = now.hour < 12
        ? 'Bom dia'
        : now.hour < 18
            ? 'Boa tarde'
            : 'Boa noite';
    final verse = app.verseOfTheDay;
    final prayer = app.prayerOfDay(morning: morning);

    void push(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));

    final last = app.lastRead;
    final dot = last?.lastIndexOf('.') ?? -1;
    final lastBook =
        dot > 0 ? app.bible.bookByAbbr(last!.substring(0, dot)) : null;
    final lastChapter =
        dot > 0 ? int.tryParse(last!.substring(dot + 1)) : null;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_date(now),
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 2),
                    Text(greeting,
                        style: Theme.of(context).textTheme.headlineSmall),
                  ],
                ),
              ),
              _Streak(days: app.streak, best: app.bestStreak),
            ],
          ),
          const SizedBox(height: 20),
          _PrayerCard(
            prayer: prayer,
            morning: morning,
            onTap: () => push(PrayerScreen(morning: morning)),
          ),
          if (verse != null) ...[
            const SizedBox(height: 14),
            Card(
              child: InkWell(
                onTap: () => showVerseActions(context, verse),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 8, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Versículo do dia',
                          style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(verse.text,
                            style: TextStyle(
                                fontSize:
                                    20 * app.settings.readingTextSize.scale,
                                height: 1.55,
                                fontWeight: FontWeight.w500)),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Text(verse.reference,
                                style: TextStyle(
                                    color: gold, fontWeight: FontWeight.w700)),
                          ),
                          ListenButton(
                            id: verse.id,
                            onPressed: () => NarrationService.instance
                                .toggleVerse(verse, app.verseIndex(verse)),
                          ),
                          IconButton(
                            tooltip: 'Compartilhar no status',
                            icon: const Icon(Icons.ios_share_rounded),
                            onPressed: () => shareVerseAsImage(
                                context: context,
                                text: verse.text,
                                reference: verse.reference),
                          ),
                          IconButton(
                            tooltip: 'Ler o capítulo',
                            icon: const Icon(Icons.menu_book_outlined),
                            onPressed: () => push(ChapterReaderScreen(
                              abbr: verse.bookAbbr,
                              chapter: verse.chapter,
                              highlightVerse: verse.verseNumber,
                            )),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (lastBook != null && lastChapter != null) ...[
            const SizedBox(height: 14),
            Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                leading: Icon(Icons.bookmark_outline_rounded, color: gold),
                title: Text('${lastBook.name} $lastChapter'),
                subtitle: const Text('Continuar a leitura'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => push(ChapterReaderScreen(
                    abbr: lastBook.abbr, chapter: lastChapter)),
              ),
            ),
          ],
          const SectionTitle('Como você está hoje?',
              detail: 'Uma palavra, uma oração e versículos para este momento'),
          ThemeGrid(
            themeIds: _moods,
            onTap: (id) => push(ThemeVersesScreen(
                situation: kSituations
                    .firstWhere((s) => s.themeIds.contains(id)))),
          ),
          const SizedBox(height: 14),
          Card(
            color: const Color(0xFF12302E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFF1F4B47)),
            ),
            child: ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              leading: const Icon(Icons.self_improvement_rounded,
                  size: 30, color: Color(0xFF8FD3BF)),
              title: const Text('Ansiedade agora?'),
              subtitle: const Text('Respire com Deus por 1 minuto'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => push(const BreathingScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _Streak extends StatelessWidget {
  final int days;
  final int best;
  const _Streak({required this.days, required this.best});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Dias seguidos no app. Seu recorde: $best',
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Row(
            children: [
              const Icon(Icons.local_fire_department_rounded,
                  size: 20, color: Color(0xFFEE9A5B)),
              const SizedBox(width: 6),
              Text('$days dia${days == 1 ? '' : 's'}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}

class _PrayerCard extends StatelessWidget {
  final Prayer? prayer;
  final bool morning;
  final VoidCallback onTap;
  const _PrayerCard(
      {required this.prayer, required this.morning, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const light = Color(0xFFFFF4DC);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(gradient: prayerGradient(morning)),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 18, 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(morning ? 'Oração da manhã' : 'Oração da noite',
                            style: TextStyle(
                                color: light.withOpacity(.85), fontSize: 14)),
                        const SizedBox(height: 34),
                        Text(prayer?.title ?? 'Um momento com Deus',
                            style: const TextStyle(
                                color: light,
                                fontSize: 25,
                                height: 1.2,
                                letterSpacing: -.5,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text('Ouvir ou ler',
                            style: TextStyle(
                                color: light.withOpacity(.85), fontSize: 14)),
                      ],
                    ),
                  ),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                        color: light, shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded,
                        size: 34, color: Color(0xFF1C1830)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
