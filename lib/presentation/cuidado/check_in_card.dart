import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/breathing/breathing_session.dart';
import '../oracao/prayer_screen.dart';
import '../shared/ui.dart';
import '../sos/breathing_screen.dart';
import '../state/app_state.dart';
import 'desabafo_screen.dart';

/// Descobre como a pessoa está e entrega o cuidado certo para hoje:
/// pergunta, acompanha no dia seguinte e mostra três passos simples.
class CheckInSection extends StatefulWidget {
  const CheckInSection({super.key});

  @override
  State<CheckInSection> createState() => _CheckInSectionState();
}

class _CheckInSectionState extends State<CheckInSection> {
  static const _first = [
    'ansiedade', 'tristeza', 'cansaco', 'medo', 'familia', 'gratidao', //
  ];
  static const _others = [
    'dinheiro', 'trabalho', 'solidao', 'luto', 'amor_sofrimento',
    'relacionamento', 'perdao', 'recomeco', 'decisao', 'fe', 'forca',
    'esperanca', 'proposito', 'aproximar_de_deus', 'paz', //
  ];
  bool _all = false;

  Future<void> _choose(String theme) async {
    final navigator = Navigator.of(context);
    await context.read<AppState>().checkIn(theme);
    if (!mounted) return;
    setState(() => _all = false);
    await navigator.push(careRoute(theme));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final today = app.checkInToday;
    if (today != null) return _Plan(theme: today);

    final before = app.checkInToFollowUp;
    if (before != null) return _FollowUp(theme: before, onChoose: _choose);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Como está o seu coração hoje?',
            detail: 'O app prepara o seu dia a partir da sua resposta'),
        ThemeGrid(
            themeIds: [..._first, if (_all) ..._others], onTap: _choose),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DesabafoScreen())),
          icon: const Icon(Icons.edit_note_rounded),
          label: const Text('Contar com as minhas palavras'),
        ),
        TextButton(
          onPressed: () => setState(() => _all = !_all),
          child: Text(_all ? 'Ver menos' : 'É outra coisa'),
        ),
      ],
    );
  }
}

class _FollowUp extends StatelessWidget {
  final String theme;
  final Future<void> Function(String theme) onChoose;
  const _FollowUp({required this.theme, required this.onChoose});

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(themeIcon(theme),
                      color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Da última vez: ${themeName(theme)}',
                        style: Theme.of(context).textTheme.bodySmall),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Text('Como isso está hoje?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => app.followUp(theme, better: true),
                child: const Text('Melhorou, graças a Deus'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => onChoose(theme),
                child: const Text('Ainda preciso de ajuda nisso'),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const DesabafoScreen())),
                child: const Text('Hoje é outra coisa'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// O cuidado de hoje em três passos.
class _Plan extends StatelessWidget {
  final String theme;
  const _Plan({required this.theme});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final gold = Theme.of(context).colorScheme.primary;
    final glad = theme == 'gratidao';

    Widget step(String id, IconData icon, String title, String detail,
        Route<void> Function() route) {
      final done = app.careDone.contains(id);
      return ListTile(
        leading: Icon(done ? Icons.check_circle_rounded : icon,
            color: done ? gold : null),
        title: Text(title),
        subtitle: Text(detail),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () {
          app.markCare(id);
          Navigator.of(context).push(route());
        },
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          glad ? 'Que bom! Agradeça com Deus' : 'O seu cuidado de hoje',
          detail: glad ? null : 'Preparado para: ${themeName(theme)}',
          trailing: TextButton(
              onPressed: app.clearCheckIn, child: const Text('Mudar')),
        ),
        Card(
          child: Column(
            children: [
              step('palavra', Icons.menu_book_outlined, 'Uma palavra para você',
                  'Conforto e versículos', () => careRoute(theme)),
              const Divider(),
              step(
                  'respirar',
                  Icons.self_improvement_rounded,
                  'Respirar com Deus',
                  'Um minuto com voz suave',
                  () => MaterialPageRoute<void>(
                      builder: (_) =>
                          BreathingScreen(sessionId: breathingFor([theme])))),
              const Divider(),
              step(
                  'oracao',
                  Icons.volunteer_activism_outlined,
                  'Orar sobre isso',
                  'Uma oração que você ainda não ouviu',
                  () => MaterialPageRoute<void>(
                      builder: (_) => PrayerScreen(
                          morning: DateTime.now().hour < 18,
                          themeIds: [theme]))),
            ],
          ),
        ),
      ],
    );
  }
}
