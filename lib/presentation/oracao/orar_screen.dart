import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/situation.dart';
import '../../domain/prayer/prayer_book.dart';
import '../musicas/music_list.dart';
import '../shared/ui.dart';
import '../sos/breathing_screen.dart';
import '../state/app_state.dart';
import 'prayer_screen.dart';

/// Aba "Orar": orações do dia, por necessidade, todas as orações e músicas.
class OrarScreen extends StatelessWidget {
  const OrarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    void push(Widget screen) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Row(
          children: [
            for (final morning in const [true, false]) ...[
              if (!morning) const SizedBox(width: 12),
              Expanded(
                child: _DayTile(
                  morning: morning,
                  title: app.prayerOfDay(morning: morning)?.title ?? '',
                  onTap: () => push(PrayerScreen(morning: morning)),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.format_list_bulleted_rounded),
                title: const Text('Todas as orações'),
                subtitle: Text('${app.prayers.all.length} orações em áudio'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => push(const AllPrayersScreen()),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.self_improvement_rounded),
                title: const Text('Respirar com Deus'),
                subtitle: const Text('Para momentos de ansiedade'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => push(const BreathingScreen()),
              ),
              const Divider(),
              SwitchListTile(
                secondary: const Icon(Icons.notifications_none_rounded),
                title: const Text('Lembrar às 5h e às 18h'),
                value: app.settings.prayerRemindersEnabled,
                onChanged: (v) async {
                  final ok = await app.setPrayerRemindersEnabled(v);
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text(
                          'Permita as notificações do app nas configurações do celular.'),
                    ));
                  }
                },
              ),
            ],
          ),
        ),
        const SectionTitle('Orar por uma necessidade'),
        ThemeGrid(
          themeIds: [for (final s in kSituations) s.themeIds.first],
          onTap: (id) => push(PrayerScreen(
              morning: DateTime.now().hour < 15, themeIds: [id])),
        ),
        const SectionTitle('Músicas para orar e descansar',
            detail: 'Instrumentais próprias do app'),
        const MusicList(),
      ],
    );
  }
}

class _DayTile extends StatelessWidget {
  final bool morning;
  final String title;
  final VoidCallback onTap;
  const _DayTile(
      {required this.morning, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const light = Color(0xFFFFF4DC);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 100 + MediaQuery.textScalerOf(context).scale(70),
          decoration: BoxDecoration(gradient: prayerGradient(morning)),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                      morning
                          ? Icons.wb_twilight_rounded
                          : Icons.nights_stay_outlined,
                      color: light,
                      size: 28),
                  const Spacer(),
                  Text(morning ? 'Manhã' : 'Noite',
                      style: TextStyle(
                          color: light.withOpacity(.85), fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: light,
                          fontSize: 17,
                          height: 1.25,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lista completa: manhã, noite e por necessidade.
class AllPrayersScreen extends StatelessWidget {
  const AllPrayersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final book = context.watch<AppState>().prayers;
    Widget list(List<Prayer> prayers, bool morning) => ListView.separated(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: prayers.length,
          separatorBuilder: (_, __) =>
              const Divider(indent: 20, endIndent: 20),
          itemBuilder: (context, i) {
            final prayer = prayers[i];
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(prayer.title),
              subtitle: Text(
                  prayer.theme == null
                      ? prayer.sentences.first
                      : themeName(prayer.theme!),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.play_circle_outline_rounded),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => PrayerScreen(
                  morning: morning,
                  themeIds: [if (prayer.theme != null) prayer.theme!],
                  prayerId: prayer.id,
                ),
              )),
            );
          },
        );

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Todas as orações'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Manhã'),
            Tab(text: 'Noite'),
            Tab(text: 'Necessidade'),
          ]),
        ),
        body: TabBarView(children: [
          list(book.daily(morning: true), true),
          list(book.daily(morning: false), false),
          list(book.all.where((p) => p.theme != null).toList(), true),
        ]),
      ),
    );
  }
}
