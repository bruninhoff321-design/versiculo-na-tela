import 'dart:math';

enum FeedKind { verse, phrase, comfort, act, fact, quiz, question, prayer, breath }

/// Um cartão da aba Palavra. O [id] nunca muda, para o app saber o que a
/// pessoa já viu.
class FeedCard {
  final String id;
  final FeedKind kind;
  final List<String> themes;
  final String text;
  final String? reference;

  /// Só nas perguntas: resposta e o tema que ela revela.
  final List<(String, String)> options;

  const FeedCard({
    required this.id,
    required this.kind,
    this.themes = const [],
    this.text = '',
    this.reference,
    this.options = const [],
  });
}

class FeedContent {
  final Map<FeedKind, List<FeedCard>> byKind;
  const FeedContent(this.byKind);
  const FeedContent.empty() : byKind = const {};

  static const _names = {
    'versos': FeedKind.verse,
    'frases': FeedKind.phrase,
    'atos': FeedKind.act,
    'curiosidades': FeedKind.fact,
    'perguntas': FeedKind.question,
  };

  static Map<FeedKind, List<FeedCard>> parse(Map<String, dynamic> json) => {
        for (final e in _names.entries)
          e.value: [
            for (final c in (json[e.key] as List? ?? const []))
              FeedCard(
                id: (c as Map)['id'] as String,
                kind: e.value,
                themes: (c['temas'] as List? ?? const []).cast<String>(),
                text: c['texto'] as String,
                reference: (c['ref'] as String?)?.isEmpty ?? true
                    ? null
                    : c['ref'] as String,
                options: [
                  for (final o in (c['opcoes'] as List? ?? const []))
                    ((o as List)[0] as String, o[1] as String),
                ],
              ),
          ],
      };

  /// Junta novidades baixadas, sem duplicar.
  FeedContent merge(Map<FeedKind, List<FeedCard>> extra) => FeedContent({
        for (final kind in FeedKind.values)
          kind: [
            ...?byKind[kind],
            for (final c in extra[kind] ?? const <FeedCard>[])
              if (!(byKind[kind] ?? const []).any((o) => o.id == c.id)) c,
          ],
      });

  FeedCard? byId(String id) {
    for (final list in byKind.values) {
      for (final c in list) {
        if (c.id == id) return c;
      }
    }
    return null;
  }
}

/// Monta a Palavra de cada dia. Regra principal: o que a pessoa ainda não
/// viu vem sempre antes; só quando um tipo acaba, volta o visto há mais tempo.
class FeedBuilder {
  final FeedContent content;

  /// id do cartão -> dia em que foi visto.
  final Map<String, int> seen;

  /// Necessidades de agora, da mais forte para a mais fraca.
  final List<String> needs;
  final Random random;

  FeedBuilder({
    required this.content,
    required this.seen,
    required this.needs,
    Random? random,
  }) : random = random ?? Random();

  static const _day = [
    FeedKind.phrase, FeedKind.verse, FeedKind.comfort, FeedKind.question,
    FeedKind.verse, FeedKind.act, FeedKind.phrase, FeedKind.verse,
    FeedKind.fact, FeedKind.prayer, FeedKind.verse, FeedKind.phrase, //
  ];
  static const _more = [
    FeedKind.verse, FeedKind.phrase, FeedKind.quiz, FeedKind.verse,
    FeedKind.comfort, FeedKind.phrase, FeedKind.verse, FeedKind.breath, //
  ];

  List<FeedCard> today({Set<String> avoid = const {}}) => _fill(_day, avoid);
  List<FeedCard> more({Set<String> avoid = const {}}) => _fill(_more, avoid);

  List<FeedCard> _fill(List<FeedKind> plan, Set<String> avoid) {
    final used = {...avoid};
    final out = <FeedCard>[];
    for (final kind in plan) {
      final card = pick(kind, used);
      if (card == null) continue;
      used.add(card.id);
      out.add(card);
    }
    return out;
  }

  FeedCard? pick(FeedKind kind, Set<String> used) {
    final all = [
      for (final c in content.byKind[kind] ?? const <FeedCard>[])
        if (!used.contains(c.id)) c,
    ];
    if (all.isEmpty) return null;
    var pool = all.where((c) => !seen.containsKey(c.id)).toList();
    if (pool.isEmpty) {
      // Acabou o inédito: volta o que foi visto há mais tempo.
      all.sort((a, b) => seen[a.id]!.compareTo(seen[b.id]!));
      pool = all.take(max(1, all.length ~/ 4)).toList();
    }
    // Dois em cada três falam do que a pessoa vive; o resto traz variedade.
    if (needs.isNotEmpty && random.nextInt(3) < 2) {
      final r = random.nextInt(6);
      final need = needs[min(needs.length - 1, r < 3 ? 0 : (r < 5 ? 1 : 2))];
      final match = pool.where((c) => c.themes.contains(need)).toList();
      if (match.isNotEmpty) return match[random.nextInt(match.length)];
    }
    return pool[random.nextInt(pool.length)];
  }
}
