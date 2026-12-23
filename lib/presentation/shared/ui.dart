import 'package:flutter/material.dart';

import 'package:provider/provider.dart';

import '../../data/audio/narration_service.dart';
import '../state/app_state.dart';

/// Ícone de cada sentimento ou necessidade.
IconData themeIcon(String themeId) => switch (themeId) {
      'paz' => Icons.spa_outlined,
      'ansiedade' => Icons.air_rounded,
      'medo' => Icons.shield_outlined,
      'tristeza' => Icons.water_drop_outlined,
      'cansaco' => Icons.bedtime_outlined,
      'forca' => Icons.terrain_outlined,
      'fe' => Icons.auto_awesome_outlined,
      'amor_sofrimento' => Icons.heart_broken_outlined,
      'dinheiro' => Icons.savings_outlined,
      'familia' => Icons.home_outlined,
      'trabalho' => Icons.work_outline_rounded,
      'relacionamento' => Icons.favorite_border_rounded,
      'perdao' => Icons.handshake_outlined,
      'recomeco' => Icons.restart_alt_rounded,
      'esperanca' => Icons.wb_twilight_rounded,
      'decisao' => Icons.explore_outlined,
      'proposito' => Icons.flag_outlined,
      'aproximar_de_deus' => Icons.menu_book_outlined,
      'solidao' => Icons.group_outlined,
      'fase_dificil' => Icons.thunderstorm_outlined,
      'luto' => Icons.local_florist_outlined,
      'gratidao' => Icons.volunteer_activism_outlined,
      _ => Icons.circle_outlined,
    };

/// Nome curto de cada tema.
String themeName(String themeId) => switch (themeId) {
      'paz' => 'Paz',
      'ansiedade' => 'Ansiedade',
      'medo' => 'Medo',
      'tristeza' => 'Tristeza',
      'cansaco' => 'Cansaço',
      'forca' => 'Força',
      'fe' => 'Fé',
      'amor_sofrimento' => 'Coração partido',
      'dinheiro' => 'Finanças',
      'familia' => 'Família',
      'trabalho' => 'Trabalho',
      'relacionamento' => 'Relação',
      'perdao' => 'Perdão',
      'recomeco' => 'Recomeço',
      'esperanca' => 'Esperança',
      'decisao' => 'Decisão',
      'proposito' => 'Propósito',
      'aproximar_de_deus' => 'Perto de Deus',
      'solidao' => 'Solidão',
      'fase_dificil' => 'Fase difícil',
      'luto' => 'Luto',
      'gratidao' => 'Gratidão',
      _ => themeId,
    };

/// Título de seção.
class SectionTitle extends StatelessWidget {
  final String text;
  final String? detail;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.detail, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 28, bottom: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(text,
                      style: const TextStyle(
                          fontSize: 19,
                          letterSpacing: -.3,
                          fontWeight: FontWeight.w700)),
                  if (detail != null) ...[
                    const SizedBox(height: 2),
                    Text(detail!, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

/// Quadro com ícone e nome, usado nas grades de temas.
class ThemeTile extends StatelessWidget {
  final String themeId;
  final VoidCallback onTap;
  const ThemeTile({super.key, required this.themeId, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(themeIcon(themeId),
                    size: 26, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 8),
                Text(themeName(themeId),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, height: 1.2, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      );
}

/// Grade de três colunas que cabe dentro de uma lista rolável.
class ThemeGrid extends StatelessWidget {
  final List<String> themeIds;
  final void Function(String themeId) onTap;
  const ThemeGrid({super.key, required this.themeIds, required this.onTap});

  @override
  Widget build(BuildContext context) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          mainAxisExtent: 66 + MediaQuery.textScalerOf(context).scale(32),
        ),
        itemCount: themeIds.length,
        itemBuilder: (_, i) =>
            ThemeTile(themeId: themeIds[i], onTap: () => onTap(themeIds[i])),
      );
}

/// Botão de ouvir: mostra tocar, carregando ou parar conforme o áudio [id].
class ListenButton extends StatelessWidget {
  final String id;
  final VoidCallback onPressed;
  final Color? color;
  final double size;
  final IconData idleIcon;

  const ListenButton({
    super.key,
    required this.id,
    required this.onPressed,
    this.color,
    this.size = 24,
    this.idleIcon = Icons.volume_up_outlined,
  });

  @override
  Widget build(BuildContext context) {
    final narration = NarrationService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([narration.speaking, narration.loading]),
      builder: (context, _) {
        final loading = narration.loading.value == id;
        final playing = narration.speaking.value == id;
        return IconButton(
          tooltip: loading
              ? 'Cancelar'
              : playing
                  ? 'Parar'
                  : 'Ouvir',
          color: color,
          iconSize: size,
          onPressed: onPressed,
          icon: loading
              ? SizedBox(
                  width: size - 4,
                  height: size - 4,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: color),
                )
              : Icon(playing ? Icons.stop_rounded : idleIcon),
        );
      },
    );
  }
}

/// Escolha entre a voz masculina e a feminina.
class VoicePicker extends StatelessWidget {
  const VoicePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final narration = NarrationService.instance;
    return ValueListenableBuilder<String>(
      valueListenable: narration.voice,
      builder: (context, voice, _) => SegmentedButton<String>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 'homem', label: Text('Voz masculina')),
          ButtonSegment(value: 'mulher', label: Text('Voz feminina')),
        ],
        selected: {voice},
        onSelectionChanged: (choice) async {
          final store = context.read<AppState>().localStore;
          await narration.setVoice(choice.first);
          await store.writeVoice(choice.first);
        },
      ),
    );
  }
}

/// Abre a escolha de voz.
Future<void> showVoicePicker(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Quem lê para você',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              SizedBox(height: 18),
              VoicePicker(),
            ],
          ),
        ),
      ),
    );
