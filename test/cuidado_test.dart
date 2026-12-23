import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:versiculo_na_tela/domain/cuidado/heart_profile.dart';
import 'package:versiculo_na_tela/domain/cuidado/need_detector.dart';
import 'package:versiculo_na_tela/domain/feed/feed_card.dart';

void main() {
  group('desabafo', () {
    const cases = {
      'Tô sem dinheiro e as contas estão atrasadas': 'dinheiro',
      'meu marido me traiu e foi embora': 'amor_sofrimento',
      'Minha mãe faleceu semana passada': 'luto',
      'não consigo dormir de tanta preocupação': 'ansiedade',
      'Fui demitido ontem': 'trabalho',
      'me sinto muito sozinha, ninguém me procura': 'solidao',
      'estou exausta, não dou conta de tudo': 'cansaco',
      'tenho medo da cirurgia': 'medo',
      'não consigo perdoar minha irmã': 'perdao',
      'me afastei de Deus e quero voltar': 'aproximar_de_deus',
      'hoje só quero agradecer, consegui o que pedi': 'gratidao',
      'preciso tomar uma decisão e não sei o que fazer': 'decisao',
      'estou muito triste, só choro': 'tristeza',
    };
    cases.forEach((text, theme) {
      test('"$text" -> $theme', () {
        final reading = NeedDetector.read(text);
        expect(reading.themes.first, theme);
        expect(reading.crisis, isFalse);
      });
    });

    test('risco de vida mostra ajuda humana', () {
      for (final t in [
        'eu não quero mais viver',
        'penso em suicídio',
        'queria morrer',
        'todo mundo ficaria melhor sem mim',
      ]) {
        expect(NeedDetector.read(t).crisis, isTrue, reason: t);
      }
    });

    test('violência é reconhecida', () {
      expect(NeedDetector.read('meu marido me bateu de novo').violence, isTrue);
    });

    test('texto sem pista não inventa tema', () {
      expect(NeedDetector.read('oi tudo bem').themes, isEmpty);
    });
  });

  test('o que a pessoa vive hoje pesa mais do que o de um mês atrás', () {
    final now = DateTime(2026, 12, 23);
    final heart = HeartProfile()
      ..add('luto', 10, now.subtract(const Duration(days: 40)))
      ..add('medo', 5, now);
    expect(heart.top(now), ['medo']);
    heart.relieve('medo');
    expect(heart.top(now), isEmpty);
  });

  group('Palavra do dia', () {
    final content = FeedContent(FeedContent.parse(
        jsonDecode(File('assets/cartoes.json').readAsStringSync())
            as Map<String, dynamic>));

    test('por 38 dias nenhum versículo, frase ou atitude se repete', () {
      final seen = <String, int>{};
      for (var day = 0; day < 38; day++) {
        final cards = FeedBuilder(
                content: content,
                seen: seen,
                needs: const ['medo', 'dinheiro'],
                random: Random(day))
            .today();
        for (final c in cards) {
          if (c.kind == FeedKind.verse ||
              c.kind == FeedKind.phrase ||
              c.kind == FeedKind.act) {
            expect(seen.containsKey(c.id), isFalse, reason: c.id);
          }
          seen[c.id] = day;
        }
      }
    });

    test('fala mais do que a pessoa está vivendo', () {
      var match = 0, total = 0;
      for (var i = 0; i < 40; i++) {
        for (final c in FeedBuilder(
                content: content,
                seen: const {},
                needs: const ['luto'],
                random: Random(i))
            .today()) {
          if (c.kind != FeedKind.verse) continue;
          total++;
          if (c.themes.contains('luto')) match++;
        }
      }
      expect(match / total, greaterThan(.5));
    });

    test('todo texto cabe num cartão', () {
      for (final list in content.byKind.values) {
        for (final c in list) {
          expect(c.text.length, lessThanOrEqualTo(170), reason: c.id);
        }
      }
    });
  });

  test('a tela do celular só recebe textos curtos e completos', () {
    final list = jsonDecode(File('assets/tela.json').readAsStringSync()) as List;
    expect(list.length, greaterThan(500));
    expect({for (final e in list) (e as Map)['id']}.length, list.length);
    for (final e in list) {
      final text = (e as Map)['t'] as String;
      expect(text.length, lessThanOrEqualTo(140));
      expect(RegExp(r'[.!?]$').hasMatch(text), isTrue, reason: text);
    }
  });
}
