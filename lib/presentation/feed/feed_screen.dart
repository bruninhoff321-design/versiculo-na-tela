import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/audio/narration_service.dart';
import '../../domain/feed/feed_card.dart';
import '../../domain/feed/quiz_data.dart';
import '../biblia/chapter_reader_screen.dart';
import '../oracao/prayer_screen.dart';
import '../shared/share_image.dart';
import '../shared/ui.dart';
import '../shared/verse_actions.dart';
import '../sos/breathing_screen.dart';
import '../state/app_state.dart';
import 'scene.dart';

const _cream = Color(0xFFFFF8EA);
const _gold = Color(0xFFF2D08A);

/// "Palavra": um conjunto novo de cartões por dia, em tela cheia, montado
/// com o que a pessoa ainda não viu e com o que ela está vivendo.
class FeedScreen extends StatefulWidget {
  /// Mostra só este tipo de cartão (fotos e testes).
  final List<FeedCard>? only;
  const FeedScreen({super.key, this.only});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  List<FeedCard> _today = const [];
  List<FeedCard> _more = const [];
  final _page = PageController();
  final _answered = <String, int>{};
  int _index = 0;
  bool _autoPlay = false;
  bool _extra = false;
  bool _counted = false;
  DateTime _loadedOn = DateTime.now();
  late final AppState _app = context.read<AppState>();

  /// Cartões + a tela de encerramento do dia + os extras, se pedidos.
  int get _count => _today.length + 1 + (_extra ? _more.length : 0);

  FeedCard? _at(int i) {
    if (i < _today.length) return _today[i];
    if (i == _today.length) return null;
    return _more[i - _today.length - 1];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _today = widget.only ?? _app.todayCards();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _seen(0);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _page.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Virou o dia com o app aberto: entra a Palavra nova.
    final now = DateTime.now();
    if (state != AppLifecycleState.resumed || widget.only != null) return;
    if (now.day == _loadedOn.day && now.month == _loadedOn.month) return;
    _loadedOn = now;
    setState(() {
      _today = _app.todayCards();
      _more = const [];
      _extra = false;
      _index = 0;
      _counted = false;
    });
    if (_page.hasClients) _page.jumpToPage(0);
  }

  void _seen(int i) {
    final card = i < _count ? _at(i) : null;
    if (card != null && widget.only == null) {
      unawaited(_app.markCardSeen(card.id));
    }
  }

  void _onPage(int i) {
    setState(() {
      _index = i;
      if (_extra && i >= _count - 3) _loadMore();
    });
    _seen(i);
    if (!_counted && i >= 4) {
      _counted = true;
      unawaited(_app.registerActivity());
    }
    final card = _at(i);
    if (_autoPlay && card != null && _hasAudio(card)) {
      _listen(card);
    } else {
      unawaited(NarrationService.instance.stop());
    }
  }

  void _loadMore() {
    final used = {
      for (final c in _today) c.id,
      for (final c in _more) c.id,
    };
    _more = [..._more, ..._app.moreCards(used)];
  }

  void _continue() {
    setState(() {
      _extra = true;
      _loadMore();
    });
    unawaited(_page.nextPage(
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut));
  }

  void _answer(FeedCard card, int option) {
    if (_answered.containsKey(card.id)) return;
    setState(() {
      _answered[card.id] = option;
      final theme = card.options[option].$2;
      if (_index < _today.length) {
        _today = _app.answerQuestion(_today, _index, theme);
      }
    });
  }

  static bool _hasAudio(FeedCard c) =>
      c.kind == FeedKind.verse || c.kind == FeedKind.comfort;

  static String audioId(FeedCard c) => c.kind == FeedKind.comfort
      ? 'conforto:${c.id.substring(2)}'
      : c.id.substring(2);

  void _listen(FeedCard card) {
    final narration = NarrationService.instance;
    if (card.kind == FeedKind.comfort) {
      final parts = card.id.substring(2).split('.');
      unawaited(narration.toggleComfort(parts[0], int.parse(parts[1])));
      return;
    }
    final verse = _app.verseById(card.id.substring(2));
    if (verse != null) {
      unawaited(narration.toggleVerse(verse, _app.verseIndex(verse)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_today.isEmpty) {
      return const Center(child: Text('A Palavra de hoje não pôde ser aberta.'));
    }
    return Stack(
      children: [
        PageView.builder(
          controller: _page,
          scrollDirection: Axis.vertical,
          onPageChanged: _onPage,
          itemCount: _count,
          itemBuilder: (context, i) {
            final card = _at(i);
            if (card == null) return _TodayEnd(onContinue: _continue);
            return _CardPage(
              key: ValueKey(card.id),
              card: card,
              answered: _answered[card.id],
              onAnswer: (option) => _answer(card, option),
              onListen: _hasAudio(card) ? () => _listen(card) : null,
            );
          },
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: _index <= _today.length
                      ? _Progress(total: _today.length, current: _index)
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: _autoPlay ? _gold : _cream,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    textStyle: const TextStyle(
                        fontFamily: 'Manrope',
                        fontSize: 13,
                        fontWeight: FontWeight.w700),
                  ),
                  onPressed: () {
                    setState(() => _autoPlay = !_autoPlay);
                    final card = _at(_index);
                    if (!_autoPlay) {
                      unawaited(NarrationService.instance.stop());
                    } else if (card != null && _hasAudio(card)) {
                      _listen(card);
                    }
                  },
                  icon: Icon(
                      _autoPlay
                          ? Icons.headphones_rounded
                          : Icons.headphones_outlined,
                      size: 20),
                  label: Text(_autoPlay ? 'Lendo' : 'Ouvir tudo',
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.2)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  final int total;
  final int current;
  const _Progress({required this.total, required this.current});

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Cartão ${math.min(current + 1, total)} de $total de hoje',
        child: Row(
          children: [
            for (var i = 0; i < total; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.only(right: 3),
                  height: 3,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: i <= current ? _gold : Colors.white.withOpacity(.22),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _CardPage extends StatelessWidget {
  final FeedCard card;
  final int? answered;
  final void Function(int option) onAnswer;
  final VoidCallback? onListen;

  const _CardPage({
    super.key,
    required this.card,
    required this.answered,
    required this.onAnswer,
    required this.onListen,
  });

  static Scene sceneOf(FeedCard card) {
    final hash = card.id.codeUnits.fold<int>(7, (a, b) => (a * 31 + b) & 0xFFFFF);
    return switch (card.kind) {
      FeedKind.breath => Scene.sea,
      FeedKind.quiz || FeedKind.fact => Scene.night,
      FeedKind.act => Scene.field,
      _ => Scene.values[hash % Scene.values.length],
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = card.themes.isEmpty ? null : themeName(card.themes.first);
    final body = switch (card.kind) {
      FeedKind.quiz => _QuizBody(question: kQuiz[int.parse(card.id.substring(2))]),
      FeedKind.question =>
        _QuestionBody(card: card, answered: answered, onAnswer: onAnswer),
      FeedKind.prayer => _InviteBody(
          icon: Icons.volunteer_activism_outlined,
          title: 'Vamos orar?',
          text: 'Uma oração sobre ${theme?.toLowerCase()}, separada para este '
              'momento.',
          action: 'Ouvir a oração',
          screen: () => PrayerScreen(
              morning: DateTime.now().hour < 18, themeIds: card.themes)),
      FeedKind.breath => _InviteBody(
          icon: Icons.self_improvement_rounded,
          title: 'Pare um minuto',
          text: 'Solte os ombros e respire com Deus. Uma voz suave conduz você.',
          action: 'Respirar agora',
          screen: () => BreathingScreen(sessionId: card.id.substring(2))),
      _ => _TextBody(card: card, theme: theme, onListen: onListen),
    };
    return CustomPaint(
      painter: ScenePainter(sceneOf(card), card.id.hashCode & 0xFFFF),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(top: 60),
          child: body,
        ),
      ),
    );
  }
}

/// Versículo, frase, palavra de conforto, atitude ou curiosidade.
class _TextBody extends StatelessWidget {
  final FeedCard card;
  final String? theme;
  final VoidCallback? onListen;
  const _TextBody(
      {required this.card, required this.theme, required this.onListen});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final isVerse = card.kind == FeedKind.verse;
    final verse = isVerse ? app.verseById(card.id.substring(2)) : null;
    final reference = verse?.reference ?? card.reference;
    final label = switch (card.kind) {
      FeedKind.verse => 'Palavra de Deus',
      FeedKind.phrase => 'Para guardar hoje',
      FeedKind.comfort => 'Uma palavra para o seu coração',
      FeedKind.act => 'Uma atitude para hoje',
      _ => 'Você sabia?',
    };
    final liked = verse != null
        ? app.favoriteIds.contains(verse.id)
        : app.likedCards.contains(card.id);
    final shown = isVerse ? '“${card.text}”' : card.text;

    void like() => verse != null
        ? app.toggleFavorite(verse.id)
        : app.toggleLikedCard(card);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTap: () {
        if (!liked) like();
      },
      onLongPress:
          verse == null ? null : () => showVerseActions(context, verse),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(30, 12, 30, 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: _cream.withOpacity(.8), fontSize: 14)),
                  const SizedBox(height: 18),
                  Flexible(child: FitText(shown)),
                  if (reference != null) ...[
                    const SizedBox(height: 18),
                    Text(reference,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: _gold,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                  ],
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _Action(
                  icon: Icon(
                      liked
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: liked ? const Color(0xFFF4A3B4) : _cream),
                  label: 'Amém',
                  onTap: like,
                ),
                if (onListen != null)
                  _ListenAction(
                      id: _FeedScreenState.audioId(card), onTap: onListen!),
                _Action(
                  icon: const Icon(Icons.ios_share_rounded, color: _cream),
                  label: 'Enviar',
                  onTap: () => shareVerseAsImage(
                    context: context,
                    text: card.text,
                    reference: reference ?? '',
                    quoted: isVerse,
                  ),
                ),
                if (verse != null)
                  _Action(
                    icon: const Icon(Icons.menu_book_outlined, color: _cream),
                    label: 'Ler mais',
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => ChapterReaderScreen(
                                abbr: verse.bookAbbr,
                                chapter: verse.chapter,
                                highlightVerse: verse.verseNumber))),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  const _Action({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(dimension: 28, child: Center(child: icon)),
              const SizedBox(height: 4),
              Text(label,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.2),
                  style: const TextStyle(
                      color: _cream,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );
}

class _ListenAction extends StatelessWidget {
  final String id;
  final VoidCallback onTap;
  const _ListenAction({required this.id, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final narration = NarrationService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([narration.speaking, narration.loading]),
      builder: (context, _) {
        final loading = narration.loading.value == id;
        final playing = narration.speaking.value == id;
        return _Action(
          icon: loading
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.2, color: _cream))
              : Icon(playing ? Icons.stop_rounded : Icons.volume_up_outlined,
                  color: playing ? _gold : _cream),
          label: playing ? 'Parar' : 'Ouvir',
          onTap: onTap,
        );
      },
    );
  }
}

/// Texto que escolhe sozinho o maior tamanho que cabe no espaço, também
/// quando a letra do celular é grande.
class FitText extends StatelessWidget {
  final String text;
  const FitText(this.text, {super.key});

  static const _style = TextStyle(
      fontFamily: 'Manrope',
      color: _cream,
      height: 1.38,
      letterSpacing: -.2,
      fontWeight: FontWeight.w500);

  @override
  Widget build(BuildContext context) {
    final scaler =
        MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.25);
    return LayoutBuilder(
      builder: (context, box) {
        // Frase curta pode ser maior; texto longo começa menor.
        final wanted = text.length < 70 ? 30.0 : (text.length < 120 ? 26.0 : 23.0);
        var size = wanted;
        while (size > 14) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: _style.copyWith(fontSize: size)),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout(maxWidth: box.maxWidth);
          final fits = painter.height <= box.maxHeight;
          painter.dispose();
          if (fits) break;
          size -= 1;
        }
        return Text(text,
            textAlign: TextAlign.center,
            textScaler: scaler,
            style: _style.copyWith(fontSize: size));
      },
    );
  }
}

/// Miolo rolável e centralizado das páginas com botões.
class _Centered extends StatelessWidget {
  final List<Widget> children;
  const _Centered({required this.children});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 40),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children),
        ),
      );
}

const _titleStyle = TextStyle(
    color: _cream,
    fontSize: 25,
    height: 1.3,
    letterSpacing: -.4,
    fontWeight: FontWeight.w700);

final _glass = OutlinedButton.styleFrom(
  foregroundColor: _cream,
  backgroundColor: Colors.white.withOpacity(.10),
  side: BorderSide(color: Colors.white.withOpacity(.18)),
  minimumSize: const Size.fromHeight(54),
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
);

class _QuestionBody extends StatelessWidget {
  final FeedCard card;
  final int? answered;
  final void Function(int option) onAnswer;
  const _QuestionBody(
      {required this.card, required this.answered, required this.onAnswer});

  @override
  Widget build(BuildContext context) => _Centered(children: [
        Text('Me conta',
            textAlign: TextAlign.center,
            style: TextStyle(color: _cream.withOpacity(.8), fontSize: 14)),
        const SizedBox(height: 12),
        Text(card.text, textAlign: TextAlign.center, style: _titleStyle),
        const SizedBox(height: 28),
        for (var i = 0; i < card.options.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: OutlinedButton(
              style: answered == i
                  ? _glass.copyWith(
                      backgroundColor: const WidgetStatePropertyAll(_gold),
                      foregroundColor:
                          const WidgetStatePropertyAll(Color(0xFF1B160A)))
                  : _glass,
              onPressed: () => onAnswer(i),
              child: Text(card.options[i].$1, textAlign: TextAlign.center),
            ),
          ),
        const SizedBox(height: 10),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: answered == null ? 0 : 1,
          child: const Text(
              'Obrigado por contar. As próximas palavras são para isso.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _cream)),
        ),
      ]);
}

class _InviteBody extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final String action;
  final Widget Function() screen;
  const _InviteBody(
      {required this.icon,
      required this.title,
      required this.text,
      required this.action,
      required this.screen});

  @override
  Widget build(BuildContext context) => _Centered(children: [
        Icon(icon, size: 52, color: _gold),
        const SizedBox(height: 20),
        Text(title, textAlign: TextAlign.center, style: _titleStyle),
        const SizedBox(height: 12),
        Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _cream, fontSize: 17, height: 1.5)),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => screen())),
          child: Text(action),
        ),
      ]);
}

/// Fim da Palavra de hoje: fecha o dia bem e deixa o gosto do amanhã.
class _TodayEnd extends StatelessWidget {
  final VoidCallback onContinue;
  const _TodayEnd({required this.onContinue});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return CustomPaint(
      painter: const ScenePainter(Scene.dawn, 4),
      child: SafeArea(
        child: _Centered(children: [
          const Icon(Icons.wb_twilight_rounded, size: 52, color: _gold),
          const SizedBox(height: 20),
          const Text('Esta foi a sua Palavra de hoje',
              textAlign: TextAlign.center, style: _titleStyle),
          const SizedBox(height: 12),
          Text(
              app.streak > 1
                  ? 'Você está há ${app.streak} dias seguidos com Deus. '
                      'Amanhã tem outra, toda nova.'
                  : 'Guarde uma delas no coração. Amanhã tem outra, toda nova.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _cream, fontSize: 17, height: 1.5)),
          const SizedBox(height: 28),
          OutlinedButton(
              style: _glass,
              onPressed: onContinue,
              child: const Text('Quero mais agora')),
        ]),
      ),
    );
  }
}

class _QuizBody extends StatefulWidget {
  final QuizQuestion question;
  const _QuizBody({required this.question});

  @override
  State<_QuizBody> createState() => _QuizBodyState();
}

class _QuizBodyState extends State<_QuizBody> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return _Centered(children: [
      Text('Quiz da Bíblia',
          textAlign: TextAlign.center,
          style: TextStyle(color: _cream.withOpacity(.8), fontSize: 14)),
      const SizedBox(height: 12),
      Text(q.question, textAlign: TextAlign.center, style: _titleStyle),
      const SizedBox(height: 26),
      for (var i = 0; i < q.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: OutlinedButton(
            style: _picked == null
                ? _glass
                : _glass.copyWith(
                    backgroundColor: WidgetStatePropertyAll(i == q.answer
                        ? const Color(0xFF2B7D5A)
                        : i == _picked
                            ? const Color(0xFF9C4A40)
                            : Colors.white.withOpacity(.06))),
            onPressed: () {
              if (_picked == null) setState(() => _picked = i);
            },
            child: Text(q.options[i], textAlign: TextAlign.center),
          ),
        ),
      if (_picked != null) ...[
        const SizedBox(height: 10),
        Text(
            '${_picked == q.answer ? 'Isso mesmo!' : 'Quase!'} ${q.explanation}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _cream, height: 1.5)),
      ],
    ]);
  }
}
