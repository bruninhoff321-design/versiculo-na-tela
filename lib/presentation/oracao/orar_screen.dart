import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/models/situation.dart';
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
    final hour = DateTime.now().hour;
    final nightOpen = hour >= 18 || hour < 3;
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
                  title: morning || nightOpen
                      ? app.prayerOfDay(morning: morning)?.title ?? ''
                      : 'Chega às 18h',
                  locked: !morning && !nightOpen,
                  onTap: () {
                    if (morning || nightOpen) {
                      push(PrayerScreen(morning: morning));
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('A oração da noite chega às 18h. '
                              'Amanhã cedo tem outra nova.')));
                    }
                  },
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Card(
          child: Column(
            children: [
              if (app.savedPrayerIds.isNotEmpty) ...[
                ListTile(
                  leading: const Icon(Icons.bookmark_border_rounded),
                  title: const Text('Orações guardadas'),
                  subtitle: const Text('As que tocaram o seu coração'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => push(const SavedPrayersScreen()),
                ),
                const Divider(),
              ],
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
        const SectionTitle('Orar por uma necessidade',
            detail: 'Cada vez que você entra, uma oração diferente'),
        ThemeGrid(
          themeIds: [for (final s in kSituations) s.themeIds.first],
          onTap: (id) => push(PrayerScreen(
              morning: DateTime.now().hour < 18, themeIds: [id])),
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
  final bool locked;
  final VoidCallback onTap;
  const _DayTile(
      {required this.morning,
      required this.title,
      required this.locked,
      required this.onTap});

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
                      locked
                          ? Icons.schedule_rounded
                          : morning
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

/// Só as orações que a pessoa escolheu guardar.
class SavedPrayersScreen extends StatelessWidget {
  const SavedPrayersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final list = [
      for (final id in app.savedPrayerIds)
        if (app.prayers.byId(id) case final p?) p,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Orações guardadas')),
      body: list.isEmpty
          ? const Center(child: Text('Você ainda não guardou orações.'))
          : ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) =>
                  const Divider(indent: 20, endIndent: 20),
              itemBuilder: (context, i) => ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(list[i].title),
                subtitle: Text(list[i].sentences.first,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: const Icon(Icons.play_circle_outline_rounded),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => PrayerScreen(
                            morning: list[i].period != 'noite',
                            prayerId: list[i].id))),
              ),
            ),
    );
  }
}
