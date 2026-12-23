import 'prayer_book.dart';

/// Guarda qual oração foi de cada dia, para nenhuma se repetir enquanto
/// houver uma nova.
class PrayerLog {
  /// "manha" ou "noite" -> dia (AAAA-MM-DD) -> oração.
  final Map<String, Map<String, String>> days;

  /// Orações por necessidade: quando cada uma foi aberta pela última vez.
  final Map<String, int> opened;

  PrayerLog({Map<String, Map<String, String>>? days, Map<String, int>? opened})
      : days = days ?? {},
        opened = opened ?? {};

  factory PrayerLog.fromJson(Map<String, dynamic> json) => PrayerLog(
        days: {
          for (final e in (json['dias'] as Map? ?? const {}).entries)
            e.key as String: (e.value as Map).cast<String, String>(),
        },
        opened: (json['abertas'] as Map? ?? const {}).cast<String, int>(),
      );

  Map<String, dynamic> toJson() => {'dias': days, 'abertas': opened};

  /// O dia da oração vira às 3h: quem ora depois da meia-noite ainda está
  /// na noite de ontem.
  static String dayOf(DateTime now) {
    final d = now.subtract(const Duration(hours: 3));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  /// Oração do dia. Devolve também se foi escolhida agora (para salvar).
  (Prayer?, bool) forDay(List<Prayer> list, String period, String day) {
    if (list.isEmpty) return (null, false);
    final log = days.putIfAbsent(period, () => {});
    final chosen = log[day];
    for (final p in list) {
      if (p.id == chosen) return (p, false);
    }
    final next = _next(list, log);
    log[day] = next.id;
    return (next, true);
  }

  /// A próxima, sem marcar: serve para baixar o áudio de amanhã.
  Prayer? peek(List<Prayer> list, String period) =>
      list.isEmpty ? null : _next(list, days[period] ?? const {});

  static Prayer _next(List<Prayer> list, Map<String, String> log) {
    final last = <String, String>{};
    log.forEach((day, id) {
      if ((last[id] ?? '').compareTo(day) < 0) last[id] = day;
    });
    for (final p in list) {
      if (!last.containsKey(p.id)) return p;
    }
    return list.reduce(
        (a, b) => last[a.id]!.compareTo(last[b.id]!) <= 0 ? a : b);
  }

  /// Para uma necessidade: a inédita, ou a aberta há mais tempo.
  Prayer? forNeed(List<Prayer> list, {String? except}) {
    final pool = list.where((p) => p.id != except).toList();
    if (pool.isEmpty) return list.isEmpty ? null : list.first;
    return pool.reduce(
        (a, b) => (opened[a.id] ?? 0) <= (opened[b.id] ?? 0) ? a : b);
  }
}
