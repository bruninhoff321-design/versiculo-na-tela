import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ajustes/ajustes_screen.dart';
import '../../domain/models/app_settings.dart';
import '../cuidado/desabafo_screen.dart';
import '../favoritos/favoritos_screen.dart';
import '../historico/historico_screen.dart';
import '../shared/widget_setup.dart';
import '../state/app_state.dart';

/// Aba "Mais": progresso, favoritos, histórico, widget e ajustes.
class MaisScreen extends StatelessWidget {
  const MaisScreen({super.key});

  void _push(BuildContext context, String title, Widget body) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: body),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final gold = Theme.of(context).colorScheme.primary;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _Stat(value: '${app.streak}', label: 'dias seguidos'),
                _Stat(value: '${app.bestStreak}', label: 'recorde'),
                _Stat(
                    value: '${app.chaptersRead.length}', label: 'capítulos'),
                _Stat(value: '${app.favoriteIds.length}', label: 'favoritos'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          leading: Icon(Icons.favorite_rounded, color: gold),
          title: const Text('Favoritos'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _push(context, 'Favoritos', const FavoritosScreen()),
        ),
        ListTile(
          leading: Icon(Icons.history_rounded, color: gold),
          title: const Text('Histórico'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _push(context, 'Histórico', const HistoricoScreen()),
        ),
        ListTile(
          leading: Icon(Icons.edit_note_rounded, color: gold),
          title: const Text('Contar o que estou vivendo'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DesabafoScreen())),
        ),
        ListTile(
          leading: Icon(Icons.widgets_rounded, color: gold),
          title: const Text('Palavra na tela do celular'),
          subtitle: Text('Mostra: ${app.settings.widgetContent.label.toLowerCase()}'),
          trailing: IconButton(
            tooltip: 'Trocar agora',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              await app.changeWidgetNow();
              messenger.showSnackBar(const SnackBar(
                  content: Text('Palavra trocada na tela do celular.')));
            },
          ),
          onTap: () => addWidgetToHome(context),
        ),
        const Divider(),
        ListTile(
          leading: Icon(Icons.church_rounded, color: gold),
          title: const Text('Minha tradição'),
          subtitle: Text(app.isCatholic
              ? 'Católica'
              : 'Evangélica'),
          trailing: const Icon(Icons.swap_horiz_rounded),
          onTap: () => app.setTradition(app.isCatholic ? 'evangelico' : 'catolico'),
        ),
        ListTile(
          leading: Icon(Icons.settings_rounded, color: gold),
          title: const Text('Ajustes'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => _push(context, 'Ajustes', const AjustesScreen()),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
