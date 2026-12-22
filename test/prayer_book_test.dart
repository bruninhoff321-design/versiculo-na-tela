import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:versiculo_na_tela/domain/prayer/prayer_book.dart';

void main() {
  final book = PrayerBook.fromJson(
      jsonDecode(File('assets/oracoes.json').readAsStringSync()) as List);

  test('a oração do dia não se repete em 30 dias seguidos', () {
    for (final morning in [true, false]) {
      final list = book.daily(morning: morning);
      expect(list.length, 30);
      final seen = <String>{};
      for (var i = 0; i < 30; i++) {
        final day = DateTime(2026, 12, 20 + i);
        final prayer = list[PrayerBook.indexForDay(day, list.length)];
        expect(seen.add(prayer.sentences.join(' ')), isTrue);
      }
    }
  });

  test('cada necessidade tem mais de uma oração, e os textos são únicos', () {
    final themes = {for (final p in book.all) if (p.theme != null) p.theme!};
    expect(themes.length, 22);
    for (final theme in themes) {
      expect(book.forThemes([theme]).length, greaterThan(1));
    }
    expect({for (final p in book.all) p.sentences.join(' ')}.length,
        book.all.length);
  });

  test('toda oração tem áudio e tempos nas duas vozes', () {
    for (final voice in ['homem', 'mulher']) {
      for (final p in book.all) {
        expect(File('assets/oracoes/$voice/${p.id}.m4a').existsSync(), isTrue,
            reason: '$voice/${p.id}');
        expect(p.timesFor(voice).length, p.sentences.length);
      }
      final comfort = (jsonDecode(File('assets/palavras_conforto.json')
          .readAsStringSync()) as Map)['mensagens'] as Map;
      comfort.forEach((theme, list) {
        for (var i = 0; i < (list as List).length; i++) {
          expect(File('assets/conforto/$voice/${theme}_$i.m4a').existsSync(),
              isTrue,
              reason: '$voice/${theme}_$i');
        }
      });
    }
  });
}
