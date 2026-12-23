import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:versiculo_na_tela/domain/prayer/prayer_book.dart';
import 'package:versiculo_na_tela/domain/prayer/prayer_log.dart';

void main() {
  final book = PrayerBook.fromJson(
      jsonDecode(File('assets/oracoes.json').readAsStringSync()) as List);

  test('a oração do dia não se repete em 90 dias, mesmo reabrindo o app', () {
    var log = PrayerLog();
    for (final period in ['manha', 'noite']) {
      final list = book.daily(morning: period == 'manha');
      expect(list.length, greaterThanOrEqualTo(90));
      final seen = <String>{};
      for (var i = 0; i < 90; i++) {
        final day = PrayerLog.dayOf(DateTime(2026, 12, 23 + i, 8));
        final (prayer, isNew) = log.forDay(list, period, day);
        expect(isNew, isTrue);
        expect(log.forDay(list, period, day).$1!.id, prayer!.id);
        expect(seen.add(prayer.sentences.join(' ')), isTrue);
        // Salva e lê de novo, como ao fechar e abrir o app.
        log = PrayerLog.fromJson(
            jsonDecode(jsonEncode(log.toJson())) as Map<String, dynamic>);
      }
    }
  });

  test('depois da meia-noite ainda vale a noite de ontem', () {
    expect(PrayerLog.dayOf(DateTime(2026, 12, 24, 1)), '2026-12-23');
    expect(PrayerLog.dayOf(DateTime(2026, 12, 24, 5)), '2026-12-24');
  });

  test('por necessidade, só repete depois de passar por todas', () {
    final log = PrayerLog();
    final list = book.forThemes(['medo']);
    final seen = <String>{};
    for (var i = 0; i < list.length; i++) {
      final p = log.forNeed(list)!;
      log.opened[p.id] = i + 1;
      expect(seen.add(p.id), isTrue);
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

  test('o catálogo completa as orações da nuvem e traz novas', () {
    Prayer make(String id, {bool cloud = true, bool timed = false}) => Prayer(
        id: id,
        period: 'manha',
        theme: null,
        title: id,
        sentences: const ['Amém, Senhor.'],
        cloud: cloud,
        times: timed ? const {'homem': [1.8]} : const {});
    final merged = PrayerBook([make('a'), make('b', cloud: false)]).merge(
        PrayerBook([make('a', timed: true), make('b', timed: true), make('c')]));
    expect([for (final p in merged.all) p.id], ['a', 'b', 'c']);
    expect(merged.byId('a')!.timesFor('homem'), [1.8]);
    expect(merged.byId('b')!.cloud, isFalse);
  });

  test('toda oração tem áudio e tempos nas duas vozes', () {
    for (final voice in ['homem', 'mulher']) {
      for (final p in book.all) {
        if (!p.cloud) {
          expect(
              File('assets/oracoes/$voice/${p.id}.m4a').existsSync(), isTrue,
              reason: '$voice/${p.id}');
          expect(p.timesFor(voice).length, p.sentences.length);
        }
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
