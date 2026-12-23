import 'dart:math' as math;

/// O que a pessoa está vivendo, aprendido só com o que ela faz no app.
/// Cada sinal perde força com o tempo: a dor de um mês atrás não decide o
/// que aparece hoje. Nada disso sai do celular.
class HeartProfile {
  /// Dias para um sinal perder metade do peso.
  static const halfLifeDays = 7.0;
  static const _maxEvents = 300;

  final List<({int at, String theme, double weight})> _events;
  HeartProfile([List<({int at, String theme, double weight})>? events])
      : _events = [...?events];

  factory HeartProfile.fromJson(List<dynamic> json) => HeartProfile([
        for (final e in json)
          (
            at: (e as List)[0] as int,
            theme: e[1] as String,
            weight: (e[2] as num).toDouble(),
          ),
      ]);

  List<dynamic> toJson() => [
        for (final e in _events) [e.at, e.theme, e.weight],
      ];

  void add(String theme, double weight, DateTime now) {
    _events.add((at: now.millisecondsSinceEpoch, theme: theme, weight: weight));
    if (_events.length > _maxEvents) {
      _events.removeRange(0, _events.length - _maxEvents);
    }
  }

  /// A pessoa disse que melhorou: esse tema deixa de puxar o conteúdo.
  void relieve(String theme) => _events.removeWhere((e) => e.theme == theme);

  void clear() => _events.clear();

  Map<String, double> scores(DateTime now) {
    final out = <String, double>{};
    for (final e in _events) {
      final days = math.max(0, now.millisecondsSinceEpoch - e.at) /
          Duration.millisecondsPerDay;
      out[e.theme] = (out[e.theme] ?? 0) +
          e.weight * math.pow(.5, days / halfLifeDays).toDouble();
    }
    return out;
  }

  /// Necessidades de agora, da mais forte para a mais fraca.
  List<String> top(DateTime now, {int max = 3}) {
    final list = scores(now).entries.where((e) => e.value >= .8).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final e in list.take(max)) e.key];
  }
}
