/// O que a pessoa faz agora na respiração guiada.
enum BreathPhase { intro, inhale, hold, exhale, closing }

/// Momento exato da sessão.
class BreathMoment {
  final BreathPhase phase;

  /// Quanto da fase já passou, de 0 a 1.
  final double progress;

  /// Respiração atual (0 na primeira).
  final int cycle;
  const BreathMoment(this.phase, this.progress, this.cycle);

  /// Tamanho do círculo, de 0 (vazio) a 1 (cheio).
  double get fullness {
    double ease(double x) => x * x * (3 - 2 * x);
    return switch (phase) {
      BreathPhase.inhale => ease(progress),
      BreathPhase.hold => 1,
      BreathPhase.exhale => 1 - ease(progress),
      _ => 0,
    };
  }
}

/// Uma sessão de respiração guiada, com áudio gravado nas duas vozes
/// (assets/respire/<voz>/<id>.m4a).
class BreathingSession {
  static const inhale = 4.0, hold = 2.0, exhale = 6.0;
  static const cycleSeconds = inhale + hold + exhale;

  final String id;
  final String title;
  final String theme;
  final String verse;
  final String reference;
  final String intro;
  final String closing;

  /// Frase ao inspirar e ao soltar, em cada respiração.
  final List<(String, String)> cycles;

  /// Por voz: segundo em que a primeira respiração começa e duração total.
  final Map<String, (double, double)> times;

  const BreathingSession({
    required this.id,
    required this.title,
    required this.theme,
    required this.verse,
    required this.reference,
    required this.intro,
    required this.closing,
    required this.cycles,
    this.times = const {},
  });

  factory BreathingSession.fromJson(Map<String, dynamic> json) =>
      BreathingSession(
        id: json['id'] as String,
        title: json['titulo'] as String,
        theme: json['tema'] as String,
        verse: json['versiculo'] as String,
        reference: json['referencia'] as String,
        intro: json['intro'] as String,
        closing: json['fim'] as String,
        cycles: [
          for (final c in json['ciclos'] as List)
            ((c as List)[0] as String, c[1] as String),
        ],
        times: {
          for (final e in (json['tempos'] as Map? ?? const {}).entries)
            e.key as String: (
              ((e.value as List)[0] as num).toDouble(),
              ((e.value as List)[1] as num).toDouble(),
            ),
        },
      );

  double startFor(String voice) => times[voice]?.$1 ?? 8;
  double endFor(String voice) =>
      times[voice]?.$2 ?? startFor(voice) + breathingSeconds + 10;
  double get breathingSeconds => cycles.length * cycleSeconds;

  BreathMoment momentAt(double second, String voice) {
    final start = startFor(voice);
    final t = second - start;
    if (t < 0) {
      return BreathMoment(
          BreathPhase.intro, (second / start).clamp(0, 1).toDouble(), 0);
    }
    if (t >= breathingSeconds) {
      final rest = endFor(voice) - start - breathingSeconds;
      return BreathMoment(
          BreathPhase.closing,
          rest <= 0 ? 1 : ((t - breathingSeconds) / rest).clamp(0, 1).toDouble(),
          cycles.length - 1);
    }
    final cycle = t ~/ cycleSeconds;
    final inCycle = t - cycle * cycleSeconds;
    if (inCycle < inhale) {
      return BreathMoment(BreathPhase.inhale, inCycle / inhale, cycle);
    }
    if (inCycle < inhale + hold) {
      return BreathMoment(BreathPhase.hold, (inCycle - inhale) / hold, cycle);
    }
    return BreathMoment(
        BreathPhase.exhale, (inCycle - inhale - hold) / exhale, cycle);
  }

  /// Frase curta mostrada junto com a voz.
  String textFor(BreathMoment moment) => switch (moment.phase) {
        BreathPhase.intro => intro,
        BreathPhase.closing => closing,
        BreathPhase.exhale => cycles[moment.cycle].$2,
        _ => cycles[moment.cycle].$1,
      };
}

/// Sessão que combina com os temas da tela.
String breathingFor(Iterable<String> themes) {
  for (final theme in themes) {
    final id = switch (theme) {
      'cansaco' => 'descanso',
      'medo' || 'forca' || 'decisao' || 'trabalho' || 'fase_dificil' =>
        'coragem',
      'tristeza' || 'luto' || 'solidao' || 'amor_sofrimento' => 'consolo',
      'gratidao' => 'gratidao',
      _ => null,
    };
    if (id != null) return id;
  }
  return 'paz';
}
