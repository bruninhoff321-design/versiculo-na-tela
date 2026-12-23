/// Uma oração inteira, já gravada em áudio (assets/oracoes/<voz>/<id>.m4a).
class Prayer {
  final String id;
  final String period; // "manha", "noite" ou "qualquer"
  final String? theme;
  final String title;
  final List<String> sentences;

  /// Áudio na nuvem: o app baixa só quando chega o dia da oração.
  final bool cloud;

  /// Por voz, o segundo do áudio em que cada frase começa.
  final Map<String, List<double>> times;

  List<double> timesFor(String voice) => times[voice] ?? const [];

  const Prayer({
    required this.id,
    required this.period,
    required this.title,
    required this.sentences,
    this.theme,
    this.times = const {},
    this.cloud = false,
  });

  factory Prayer.fromJson(Map<String, dynamic> json) => Prayer(
        id: json['id'] as String,
        period: json['periodo'] as String,
        theme: json['tema'] as String?,
        title: json['titulo'] as String,
        sentences: (json['frases'] as List).cast<String>(),
        cloud: json['nuvem'] == true,
        times: {
          for (final entry in (json['tempos'] as Map? ?? const {}).entries)
            entry.key as String: [
              for (final t in entry.value as List) (t as num).toDouble(),
            ],
        },
      );
}

/// Todas as orações do app. A do dia avança na lista a cada dia, então só
/// volta a aparecer depois que todas as outras do período passaram.
class PrayerBook {
  final List<Prayer> all;
  const PrayerBook(this.all);
  const PrayerBook.empty() : all = const [];

  factory PrayerBook.fromJson(List<dynamic> json) => PrayerBook([
        for (final item in json) Prayer.fromJson(item as Map<String, dynamic>),
      ]);

  Prayer? byId(String id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Junta orações baixadas. As que já vieram no app sem os tempos do áudio
  /// são completadas; as gravadas dentro do app não mudam.
  PrayerBook merge(PrayerBook extra) => PrayerBook([
        for (final p in all)
          if (p.cloud && p.times.isEmpty) extra.byId(p.id) ?? p else p,
        for (final p in extra.all)
          if (byId(p.id) == null) p,
      ]);

  List<Prayer> daily({required bool morning}) =>
      all.where((p) => p.period == (morning ? 'manha' : 'noite')).toList();

  List<Prayer> forThemes(Iterable<String> themes) =>
      all.where((p) => p.theme != null && themes.contains(p.theme)).toList();
}
