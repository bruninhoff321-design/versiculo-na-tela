import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/widget_bridge/native_scheduler.dart';
import '../../domain/cuidado/need_detector.dart';
import '../../domain/models/situation.dart';
import '../shared/ui.dart';
import '../state/app_state.dart';
import '../temas/theme_verses_screen.dart';

/// A tela de cuidado de um tema.
Route<void> careRoute(String theme) => MaterialPageRoute<void>(
    builder: (_) => ThemeVersesScreen(
        situation:
            kSituations.firstWhere((s) => s.themeIds.contains(theme))));

/// A pessoa conta com as próprias palavras o que está vivendo e o app
/// entende do que ela precisa. O texto fica só nesta tela.
class DesabafoScreen extends StatefulWidget {
  /// Texto inicial (fotos e testes).
  final String initialText;
  const DesabafoScreen({super.key, this.initialText = ''});

  @override
  State<DesabafoScreen> createState() => _DesabafoScreenState();
}

class _DesabafoScreenState extends State<DesabafoScreen> {
  late final _text = TextEditingController(text: widget.initialText);
  NeedReading? _reading;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_text.text.trim().length < 3) return;
    FocusScope.of(context).unfocus();
    final reading = await context.read<AppState>().readNeed(_text.text);
    if (!mounted) return;
    if (!reading.crisis && !reading.violence && reading.themes.length == 1) {
      await Navigator.of(context)
          .pushReplacement(careRoute(reading.themes.first));
      return;
    }
    setState(() => _reading = reading);
  }

  @override
  Widget build(BuildContext context) {
    final reading = _reading;
    final small = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: const Text('Conte para Deus')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('O que está no seu coração?',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text('Escreva do seu jeito, sem se preocupar com as palavras.'),
          const SizedBox(height: 18),
          TextField(
            controller: _text,
            minLines: 5,
            maxLines: 10,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Hoje eu estou me sentindo…',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: Theme.of(context).dividerColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
          ),
          FilledButton(
              onPressed: _send, child: const Text('Receber uma palavra')),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.lock_outline_rounded, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    'O que você escreve não é salvo nem enviado a ninguém.',
                    style: small),
              ),
            ],
          ),
          if (reading != null) ...[
            const SizedBox(height: 24),
            if (reading.crisis) const _HelpCard.crisis(),
            if (reading.violence) const _HelpCard.violence(),
            if (reading.themes.isEmpty) ...[
              if (!reading.crisis && !reading.violence)
                const Text('Obrigado por contar. O que mais se parece com o '
                    'que você está vivendo?'),
              const SizedBox(height: 14),
              ThemeGrid(
                themeIds: const [
                  'tristeza', 'ansiedade', 'cansaco', 'medo', 'familia', //
                  'dinheiro', 'solidao', 'luto', 'esperanca',
                ],
                onTap: (theme) async {
                  final navigator = Navigator.of(context);
                  await context.read<AppState>().checkIn(theme);
                  await navigator.pushReplacement(careRoute(theme));
                },
              ),
            ] else ...[
              Text(
                  reading.themes.length == 1
                      ? 'Deus tem uma palavra para isso'
                      : 'Por onde você quer começar?',
                  style: const TextStyle(
                      fontSize: 19, fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              for (final theme in reading.themes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      leading: Icon(themeIcon(theme),
                          color: Theme.of(context).colorScheme.primary),
                      title: Text(themeName(theme)),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(careRoute(theme)),
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Ajuda humana, antes de qualquer outra coisa.
class _HelpCard extends StatelessWidget {
  final String title;
  final String text;
  final List<(String, String)> phones;

  const _HelpCard.crisis()
      : title = 'Você é importante, e não precisa passar por isso sem ajuda',
        text = 'Converse agora com alguém. O CVV atende de graça, 24 horas, '
            'por telefone e em cvv.org.br. Se houver perigo imediato, ligue '
            '192. Se puder, chame também uma pessoa de confiança para ficar '
            'com você.',
        phones = const [('Ligar 188 (CVV)', '188'), ('Ligar 192 (SAMU)', '192')];

  const _HelpCard.violence()
      : title = 'O que está acontecendo não é culpa sua',
        text = 'Você merece estar em segurança. O 180 orienta mulheres em '
            'situação de violência, de graça e 24 horas. Em perigo agora, '
            'ligue 190.',
        phones = const [('Ligar 180', '180'), ('Ligar 190', '190')];

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF12302E),
        margin: const EdgeInsets.only(bottom: 18),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 19, height: 1.3, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(text),
              const SizedBox(height: 16),
              for (final (label, number) in phones)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFBFEFE0),
                        foregroundColor: const Color(0xFF0D3331)),
                    onPressed: () => NativeWidgetScheduler.dial(number),
                    icon: const Icon(Icons.call_rounded),
                    label: Text(label),
                  ),
                ),
            ],
          ),
        ),
      );
}
