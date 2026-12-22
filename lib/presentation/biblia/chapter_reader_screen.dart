import 'dart:async' show unawaited;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/audio/narration_service.dart';
import '../../domain/bible/bible_book.dart';
import '../../domain/models/app_settings.dart';
import '../shared/verse_actions.dart';
import '../state/app_state.dart';
import 'biblia_screen.dart';

/// Cores do "papel" da leitura.
enum _Paper {
  escuro('Escuro', Color(0xFF0B1118), Color(0xFFECE8DF), Color(0xFFE2BB6B),
      Color(0xFF263241)),
  sepia('Sépia', Color(0xFFF3E9D6), Color(0xFF3B2F20), Color(0xFF8F5F1E),
      Color(0xFFDCCDB0)),
  claro('Claro', Color(0xFFFFFFFF), Color(0xFF1D2430), Color(0xFF8A5F17),
      Color(0xFFE2E5EA));

  final String label;
  final Color background;
  final Color ink;
  final Color accent;
  final Color line;
  const _Paper(this.label, this.background, this.ink, this.accent, this.line);
}

/// Leitura de um capítulo, com narração que acompanha o texto. Tocar num
/// versículo abre marcar, favoritar, anotar, ouvir e compartilhar.
class ChapterReaderScreen extends StatefulWidget {
  final String abbr;
  final int chapter;
  final int? highlightVerse;

  const ChapterReaderScreen({
    super.key,
    required this.abbr,
    required this.chapter,
    this.highlightVerse,
  });

  @override
  State<ChapterReaderScreen> createState() => _ChapterReaderScreenState();
}

class _ChapterReaderScreenState extends State<ChapterReaderScreen> {
  late String _abbr = widget.abbr;
  late int _chapter = widget.chapter;
  late _Paper _paper;
  final _scroll = ScrollController();
  final _focusKey = GlobalKey();
  final _spokenKey = GlobalKey();
  NarrationService get _narration => NarrationService.instance;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final saved = app.localStore.readPaper();
    _paper = _Paper.values
        .firstWhere((p) => p.name == saved, orElse: () => _Paper.escuro);
    _narration.partIndex.addListener(_followNarration);
    _narration.onFinished = _continueNarration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(app.openChapter(_abbr, _chapter));
      _scrollToFocused();
    });
  }

  @override
  void dispose() {
    _narration.partIndex.removeListener(_followNarration);
    _narration.onFinished = null;
    unawaited(_narration.stop());
    _scroll.dispose();
    super.dispose();
  }

  String get _audioId => 'cap:$_abbr.$_chapter';

  /// Leva a leitura até o versículo vindo da busca.
  void _scrollToFocused() {
    final target = widget.highlightVerse;
    if (target == null || target <= 1 || !_scroll.hasClients) return;
    final estimate = (target - 1) * 90.0;
    _scroll.jumpTo(estimate.clamp(0, _scroll.position.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(_focusKey));
  }

  void _show(GlobalKey key) {
    final target = key.currentContext;
    if (!mounted || target == null) return;
    unawaited(Scrollable.ensureVisible(target,
        alignment: .3, duration: const Duration(milliseconds: 400)));
  }

  void _followNarration() {
    if (_narration.speaking.value != _audioId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _show(_spokenKey));
  }

  /// No fim do capítulo a narração segue sozinha para o próximo.
  void _continueNarration(String id) {
    if (!mounted || id != _audioId) return;
    final app = context.read<AppState>();
    unawaited(app.markChapterRead(_abbr, _chapter));
    final next = _neighbor(app, 1);
    if (next == null) return;
    _go(next.$1, next.$2);
    _listen();
  }

  void _listen() {
    final name = context.read<AppState>().bible.bookByAbbr(_abbr)?.name ?? '';
    unawaited(_narration.toggleChapter(_abbr, _chapter, '$name $_chapter'));
  }

  void _go(String abbr, int chapter) {
    unawaited(_narration.stop());
    setState(() {
      _abbr = abbr;
      _chapter = chapter;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(context.read<AppState>().openChapter(abbr, chapter));
  }

  /// Próximo/anterior capítulo, passando para o livro seguinte no fim.
  (String, int)? _neighbor(AppState app, int delta) {
    final books = app.visibleBooks;
    final index = books.indexWhere((b) => b.abbr == _abbr);
    if (index < 0) return null;
    final target = _chapter + delta;
    if (target >= 1 && target <= books[index].chapterCount) {
      return (_abbr, target);
    }
    final nextIndex = index + delta;
    if (nextIndex < 0 || nextIndex >= books.length) return null;
    final next = books[nextIndex];
    return (next.abbr, delta > 0 ? 1 : next.chapterCount);
  }

  void _openAppearance() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refresh) {
          final app = sheetContext.watch<AppState>();
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Fundo',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final paper in _Paper.values)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                setState(() => _paper = paper);
                                refresh(() {});
                                unawaited(
                                    app.localStore.writePaper(paper.name));
                              },
                              child: Container(
                                height: 64,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: paper.background,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    width: 2,
                                    color: paper == _paper
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context).dividerColor,
                                  ),
                                ),
                                child: Text(paper.label,
                                    style: TextStyle(
                                        color: paper.ink,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const Text('Tamanho do texto',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final size in ReadingTextSize.values)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: ChoiceChip(
                              showCheckmark: false,
                              label: SizedBox(
                                width: double.infinity,
                                height: 34,
                                child: Center(
                                  child: Text('Aa',
                                      style: TextStyle(
                                          fontSize: 15 * size.scale)),
                                ),
                              ),
                              tooltip: size.label,
                              selected: app.settings.readingTextSize == size,
                              onSelected: (_) => app.updateSettings(
                                  (s) => s.copyWith(readingTextSize: size)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final book = app.bible.bookByAbbr(_abbr);
    final verses = app.bible.chapter(_abbr, _chapter);
    final scale = app.settings.readingTextSize.scale;
    final read = app.chaptersRead.contains(BibleIndex.keyFor(_abbr, _chapter));
    final prev = _neighbor(app, -1);
    final next = _neighbor(app, 1);
    final paper = _paper;

    return Scaffold(
      backgroundColor: paper.background,
      appBar: AppBar(
        backgroundColor: paper.background,
        foregroundColor: paper.ink,
        titleSpacing: 0,
        title: TextButton(
          style: TextButton.styleFrom(foregroundColor: paper.ink),
          onPressed: book == null || book.chapterCount == 1
              ? null
              : () => showChapterPicker(
                  context, book, (chapter) => _go(_abbr, chapter)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text('${book?.name ?? ''} $_chapter',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: paper.ink,
                        fontSize: 18,
                        fontWeight: FontWeight.w700)),
              ),
              const Icon(Icons.expand_more_rounded),
            ],
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Aparência da leitura',
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: _openAppearance,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: GestureDetector(
        // Arrastar para o lado troca de capítulo.
        onHorizontalDragEnd: (details) {
          final v = details.primaryVelocity ?? 0;
          if (v < -500 && next != null) _go(next.$1, next.$2);
          if (v > 500 && prev != null) _go(prev.$1, prev.$2);
        },
        child: ListenableBuilder(
          listenable:
              Listenable.merge([_narration.speaking, _narration.partIndex]),
          builder: (context, _) {
            final spoken = _narration.speaking.value == _audioId
                ? _narration.partIndex.value
                : -1;
            return ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              itemCount: verses.length + 2,
              itemBuilder: (context, i) {
                if (i == 0) return _header(book, scale);
                if (i == verses.length + 1) return _footer(app, read);
                final index = i - 1;
                final v = verses[index];
                final color = app.highlights[v.id];
                final focused = widget.highlightVerse == v.verseNumber &&
                    _abbr == widget.abbr &&
                    _chapter == widget.chapter;
                final verse = InkWell(
                  key: index == spoken
                      ? _spokenKey
                      : focused
                          ? _focusKey
                          : null,
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => showVerseActions(context, v),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: index == spoken
                          ? paper.accent.withOpacity(.20)
                          : color != null
                              ? kHighlightColors[color].withOpacity(
                                  paper == _Paper.escuro ? .28 : .5)
                              : focused
                                  ? paper.accent.withOpacity(.12)
                                  : null,
                    ),
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(
                          text: '${v.verseNumber}  ',
                          style: TextStyle(
                              color: paper.accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 13 * scale),
                        ),
                        TextSpan(text: v.text),
                        if (app.favoriteIds.contains(v.id))
                          WidgetSpan(
                            alignment: PlaceholderAlignment.middle,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Icon(Icons.favorite_rounded,
                                  size: 15, color: paper.accent),
                            ),
                          ),
                      ]),
                      style: TextStyle(
                          color: paper.ink, fontSize: 18.5 * scale, height: 1.65),
                    ),
                  ),
                );
                if (v.heading == null) return verse;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
                      child: Text(v.heading!,
                          style: TextStyle(
                              color: paper.ink.withOpacity(.7),
                              fontSize: 14.5 * scale,
                              height: 1.45)),
                    ),
                    verse,
                  ],
                );
              },
            );
          },
        ),
      ),
      bottomNavigationBar: _playerBar(prev, next),
    );
  }

  Widget _header(BibleBook? book, double scale) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(book?.group ?? '',
                      style: TextStyle(
                          color: _paper.ink.withOpacity(.65), fontSize: 14)),
                  Text(book?.name ?? '',
                      style: TextStyle(
                          color: _paper.ink,
                          fontSize: 28,
                          height: 1.2,
                          letterSpacing: -.6,
                          fontWeight: FontWeight.w700)),
                ],
              ),
            ),
            Text('$_chapter',
                style: TextStyle(
                    color: _paper.accent,
                    fontSize: 54,
                    height: 1,
                    letterSpacing: -2,
                    fontWeight: FontWeight.w400)),
          ],
        ),
      );

  Widget _footer(AppState app, bool read) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 28, 8, 0),
        child: read
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded,
                      size: 20, color: _paper.accent),
                  const SizedBox(width: 8),
                  Text('Capítulo lido', style: TextStyle(color: _paper.ink)),
                ],
              )
            : FilledButton(
                onPressed: () => app.markChapterRead(_abbr, _chapter),
                child: const Text('Marcar como lido'),
              ),
      );

  Widget _playerBar((String, int)? prev, (String, int)? next) {
    const speeds = [0.85, 1.0, 1.15, 1.3];
    return Container(
      decoration: BoxDecoration(
        color: _paper.background,
        border: Border(top: BorderSide(color: _paper.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ListenableBuilder(
            listenable:
                Listenable.merge([_narration.speaking, _narration.loading]),
            builder: (context, _) {
              final playing = _narration.speaking.value == _audioId;
              final loading = _narration.loading.value == _audioId;
              return Row(
                children: [
                  IconButton(
                    tooltip: 'Capítulo anterior',
                    color: _paper.ink,
                    disabledColor: _paper.ink.withOpacity(.3),
                    onPressed:
                        prev == null ? null : () => _go(prev.$1, prev.$2),
                    icon: const Icon(Icons.chevron_left_rounded, size: 30),
                  ),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _listen,
                      icon: loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.4, color: Color(0xFF1B160A)),
                            )
                          : Icon(playing
                              ? Icons.stop_rounded
                              : Icons.headphones_rounded),
                      label: Text(loading
                          ? 'Baixando áudio'
                          : playing
                              ? 'Parar'
                              : 'Ouvir capítulo'),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: _paper.ink,
                        minimumSize: const Size(58, 48)),
                    onPressed: () {
                      final i = speeds.indexOf(_narration.speed);
                      final value = speeds[(i + 1) % speeds.length];
                      setState(() => _narration.speed = value);
                      unawaited(_narration.setSpeed(value));
                    },
                    child: Text(
                        '${'${_narration.speed}'.replaceAll('.0', '').replaceAll('.', ',')}x',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  IconButton(
                    tooltip: 'Próximo capítulo',
                    color: _paper.ink,
                    disabledColor: _paper.ink.withOpacity(.3),
                    onPressed:
                        next == null ? null : () => _go(next.$1, next.$2),
                    icon: const Icon(Icons.chevron_right_rounded, size: 30),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
