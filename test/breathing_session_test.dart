import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:versiculo_na_tela/domain/breathing/breathing_session.dart';

void main() {
  final sessions = [
    for (final s in jsonDecode(File('assets/respire.json').readAsStringSync())
        as List)
      BreathingSession.fromJson(s as Map<String, dynamic>),
  ];

  test('cada sessão tem um minuto de respiração e áudio nas duas vozes', () {
    expect(sessions.length, 5);
    for (final s in sessions) {
      expect(s.breathingSeconds, 60);
      for (final voice in ['homem', 'mulher']) {
        expect(File('assets/respire/$voice/${s.id}.m4a').existsSync(), isTrue);
        expect(s.times[voice], isNotNull);
        expect(s.endFor(voice), greaterThan(s.startFor(voice) + 60));
      }
    }
  });

  test('as fases seguem a ordem inspira, segura, solta', () {
    final s = sessions.first;
    final start = s.startFor('homem');
    BreathMoment at(double t) => s.momentAt(start + t, 'homem');
    expect(at(-1).phase, BreathPhase.intro);
    expect(at(0.1).phase, BreathPhase.inhale);
    expect(at(5).phase, BreathPhase.hold);
    expect(at(5).fullness, 1);
    expect(at(7).phase, BreathPhase.exhale);
    expect(at(12.1).cycle, 1);
    expect(at(60.1).phase, BreathPhase.closing);
  });

  test('todo tema leva a uma sessão que existe', () {
    final ids = {for (final s in sessions) s.id};
    for (final t in ['cansaco', 'medo', 'luto', 'gratidao', 'dinheiro']) {
      expect(ids, contains(breathingFor([t])));
    }
  });
}
