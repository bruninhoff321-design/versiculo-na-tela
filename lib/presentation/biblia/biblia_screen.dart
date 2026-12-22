import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../domain/bible/bible_book.dart';
import '../state/app_state.dart';
import 'bible_search_screen.dart';
import 'chapter_reader_screen.dart';

/// Aba "Bíblia": busca, leitura em andamento e os livros por grupo.
class BibliaScreen extends StatelessWidget {
  const BibliaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final books = app.visibleBooks;
    final total = books.fold<int>(0, (sum, b) => sum + b.chapterCount);
    final read = app.chaptersRead.length;

    return DefaultTabController(
      length: 2,
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.search_rounded),
                      title: Text('Buscar palavra ou versículo',
                          style: TextStyle(
                              color: Theme.of(context).hintColor,
                              fontSize: 15.5)),
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                              builder: (_) => const BibleSearchScreen())),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            minHeight: 5,
                            value: total == 0 ? 0 : read / total,
                            backgroundColor: Theme.of(context).dividerColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Text('$read de $total capítulos lidos',
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: TabBar(tabs: [
              Tab(text: 'Antigo Testamento'),
              Tab(text: 'Novo Testamento'),
            ]),
          ),
        ],
        body: TabBarView(children: [
          _Books(books: books.where((b) => b.oldTestament).toList()),
          _Books(books: books.where((b) => !b.oldTestament).toList()),
        ]),
      ),
    );
  }
}

class _Books extends StatelessWidget {
  final List<BibleBook> books;
  const _Books({required this.books});

  @override
  Widget build(BuildContext context) {
    // Grupos na ordem em que aparecem na Bíblia.
    final groups = <String, List<BibleBook>>{};
    for (final b in books) {
      groups.putIfAbsent(b.group, () => []).add(b);
    }
    return CustomScrollView(
      slivers: [
        for (final entry in groups.entries) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
              child: Text(entry.key,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent:
                    34 + MediaQuery.textScalerOf(context).scale(42),
              ),
              itemCount: entry.value.length,
              itemBuilder: (_, i) => _BookTile(book: entry.value[i]),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }
}

class _BookTile extends StatelessWidget {
  final BibleBook book;
  const _BookTile({required this.book});

  @override
  Widget build(BuildContext context) {
    final read = context.select<AppState, int>((app) => app.chaptersRead
        .where((k) => k.startsWith('${book.abbr}.'))
        .length);
    final done = read >= book.chapterCount;
    return Card(
      child: InkWell(
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(book.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 15.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                        read > 0 && !done
                            ? '$read de ${book.chapterCount} lidos'
                            : '${book.chapterCount} capítulo${book.chapterCount == 1 ? '' : 's'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (done)
                Icon(Icons.check_circle_rounded,
                    size: 20, color: Theme.of(context).colorScheme.primary),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context) {
    if (book.chapterCount == 1) {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ChapterReaderScreen(abbr: book.abbr, chapter: 1)));
      return;
    }
    showChapterPicker(context, book, (chapter) {
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) =>
              ChapterReaderScreen(abbr: book.abbr, chapter: chapter)));
    });
  }
}

/// Grade de capítulos de um livro.
void showChapterPicker(
    BuildContext context, BibleBook book, void Function(int) onPick) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) {
      final app = sheetContext.watch<AppState>();
      final scheme = Theme.of(sheetContext).colorScheme;
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .6,
        maxChildSize: .92,
        builder: (_, controller) => Column(
          children: [
            Text(book.name,
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            Expanded(
              child: GridView.builder(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 66,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: book.chapterCount,
                itemBuilder: (_, i) {
                  final read = app.chaptersRead
                      .contains(BibleIndex.keyFor(book.abbr, i + 1));
                  return Material(
                    color: read
                        ? scheme.secondaryContainer
                        : scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        onPick(i + 1);
                      },
                      child: Center(
                        child: Text('${i + 1}',
                            style: TextStyle(
                                color: read ? scheme.primary : null,
                                fontWeight: FontWeight.w600,
                                fontSize: 16)),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}
