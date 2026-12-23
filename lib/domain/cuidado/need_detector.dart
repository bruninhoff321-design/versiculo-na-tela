import '../usecases/match_verse_for_input.dart';

/// Resultado da leitura de um desabafo.
class NeedReading {
  /// Temas encontrados, do mais forte para o mais fraco.
  final List<String> themes;

  /// Sinais de risco de vida: o app mostra ajuda humana antes de tudo.
  final bool crisis;

  /// Sinais de violência.
  final bool violence;
  const NeedReading(this.themes, {this.crisis = false, this.violence = false});
}

/// Entende, dentro do próprio celular, do que a pessoa está precisando a
/// partir do jeito como ela escreve. O texto não é salvo nem enviado.
class NeedDetector {
  static const _crisis = [
    'me matar', 'tirar minha vida', 'tirar a minha vida', 'suicid',
    'nao quero mais viver', 'nao quero viver', 'queria morrer',
    'quero morrer', 'vontade de morrer', 'acabar com minha vida',
    'acabar com a minha vida', 'melhor sem mim', 'me cortar', 'me machucar',
    'nao aguento mais viver', 'desistir da vida', 'desistir de viver',
    'sumir para sempre', 'sumir pra sempre', 'nao vejo sentido em viver', //
  ];

  static const _violence = [
    'me bate', 'me bateu', 'me agrid', 'me ameac', 'apanhei', 'apanho',
    'me espanc', 'me violent', 'abusou de mim', 'abusa de mim',
    'tenho medo dele', 'tenho medo do meu marido', //
  ];

  /// Começo de palavra ou expressão, sem acento. O número é a força.
  static const _signs = <String, Map<String, int>>{
    'ansiedade': {
      'ansios': 4, 'ansiedade': 4, 'preocupa': 3, 'nervos': 2, 'angusti': 3,
      'aflit': 3, 'aflicao': 3, 'panico': 4, 'nao consigo dormir': 3,
      'insonia': 3, 'coracao acelera': 3, 'penso demais': 3, 'agitad': 2,
      'crise': 2, 'falta de ar': 3, 'mente nao para': 3, 'cabeca nao para': 3,
    },
    'medo': {
      'medo': 4, 'assustad': 3, 'pavor': 4, 'receio': 2, 'insegur': 3,
      'exame': 2, 'cirurgia': 3, 'resultado do': 2,
    },
    'tristeza': {
      'trist': 4, 'chor': 3, 'depress': 4, 'deprimid': 4, 'desanimad': 3,
      'desanimo': 3, 'vazio': 3, 'sem vontade': 3, 'infeliz': 3,
      'decepcion': 3, 'magoad': 2, 'pra baixo': 2, //
    },
    'cansaco': {
      'cansad': 4, 'cansaco': 4, 'exaust': 4, 'esgotad': 4, 'sobrecarreg': 4,
      'sem energia': 3, 'sem forca': 2, 'nao dou conta': 3, 'nao paro': 2,
      'estress': 3,
    },
    'dinheiro': {
      'dinheiro': 4, 'grana': 4, 'divida': 4, 'devendo': 4, 'boleto': 4,
      'conta atrasad': 4, 'contas': 3, 'aluguel': 3, 'cartao': 2, 'falid': 4,
      'spc': 3, 'serasa': 3, 'financeir': 4, 'nome sujo': 4, //
    },
    'trabalho': {
      'trabalho': 3, 'emprego': 4, 'desempregad': 5, 'demitid': 5,
      'demissao': 5, 'patrao': 3, 'patroa': 3, 'chefe': 3, 'entrevista': 3,
      'curriculo': 3, 'empresa': 2, 'servico': 2, //
    },
    'familia': {
      'familia': 4, 'meu filho': 4, 'minha filha': 4, 'meus filhos': 4,
      'minha mae': 3, 'meu pai': 3, 'meus pais': 3, 'meu irmao': 3,
      'minha irma': 3, 'em casa': 1, 'minha casa': 1, 'drogas': 3, //
    },
    'relacionamento': {
      'casament': 4, 'marido': 4, 'esposa': 4, 'namorad': 3, 'noiv': 3,
      'briga': 2, 'brigam': 2, 'ciume': 3, 'meu relacionamento': 4,
    },
    'amor_sofrimento': {
      'terminou comigo': 6, 'terminamos': 5, 'termino': 4, 'separac': 5,
      'separei': 5, 'separou': 5, 'divorci': 5, 'trai': 5, 'traid': 5,
      'me largou': 5, 'me deixou': 5, 'coracao partido': 5, 'meu ex': 5,
      'minha ex': 5, 'abandonou': 4, 'esquecer ele': 4, 'esquecer ela': 4,
    },
    'luto': {
      'morreu': 6, 'faleceu': 6, 'falecimento': 6, 'luto': 6, 'perdi meu': 5,
      'perdi minha': 5, 'morte': 4, 'partiu': 3, 'velorio': 6, 'enterro': 6,
      'saudade': 3, //
    },
    'solidao': {
      'sozinh': 4, 'solidao': 5, 'ninguem me': 4, 'sem amigos': 4,
      'isolad': 3, 'abandonad': 3, 'nao tenho ninguem': 5, 'excluid': 3, //
    },
    'perdao': {
      'perdoar': 5, 'perdao': 4, 'culpa': 4, 'arrepend': 4, 'magoa': 4,
      'rancor': 5, 'raiva': 3, 'odio': 4, 'vingan': 4, 'errei': 3, //
    },
    'recomeco': {
      'recomec': 5, 'comecar de novo': 5, 'mudar de vida': 5, 'vicio': 4,
      'beber': 2, 'bebida': 3, 'alcool': 4, 'recair': 4, 'recaida': 4,
      'nova fase': 3, 'segunda chance': 4, //
    },
    'decisao': {
      'decisao': 5, 'decidir': 5, 'escolher': 4, 'escolha': 3, 'duvida': 3,
      'nao sei o que faz': 4, 'nao sei se': 3, 'indecis': 4, 'confus': 3, //
    },
    'proposito': {
      'proposito': 5, 'sentido da vida': 5, 'sonho': 3, 'objetivo': 3,
      'chamado': 3, 'futuro': 3, 'faculdade': 2, 'vocacao': 4, 'perdid': 2, //
    },
    'aproximar_de_deus': {
      'longe de deus': 6, 'afastad': 3, 'me afastei': 5, 'voltar pra deus': 6,
      'voltar para deus': 6, 'orar mais': 4, 'nao consigo orar': 5,
      'igreja': 2, 'pecado': 3, 'pequei': 4, //
    },
    'fe': {
      'fe': 3, 'nao acredito': 3, 'deus nao me ouve': 6, 'deus esqueceu': 6,
      'deus me abandonou': 6, 'duvido de deus': 6, 'sem fe': 6, //
    },
    'fase_dificil': {
      'fase dificil': 6, 'dificil': 2, 'problema': 2, 'nada da certo': 5,
      'tudo errado': 5, 'doenca': 4, 'doente': 4, 'hospital': 4, 'cancer': 5,
      'internad': 4, 'tratamento': 3, 'luta': 2, 'prova': 1, //
    },
    'forca': {
      'preciso de forca': 6, 'forca': 2, 'desistir': 3, 'fraco': 3,
      'fraca': 3, 'coragem': 3, 'superar': 3, 'vencer': 2, //
    },
    'esperanca': {
      'esperanca': 4, 'sem saida': 5, 'desesper': 5, 'nao tem jeito': 5,
      'milagre': 3, 'esperando': 1, //
    },
    'paz': {'paz': 3, 'calma': 3, 'sossego': 3, 'tranquil': 2, 'barulho': 2},
    'gratidao': {
      'gratidao': 5, 'agradec': 5, 'obrigad': 4, 'feliz': 3, 'consegui': 3,
      'gracas a deus': 5, 'abencoad': 3, 'conquist': 3, //
    },
  };

  static NeedReading read(String text) {
    final clean = ' ${MatchVerseForInputUseCase.normalize(text).replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r' +'), ' ')} ';
    // Só no começo de palavra: "fe" não pode achar "feriado"... por isso
    // termos muito curtos exigem a palavra inteira.
    bool has(String term) =>
        clean.contains(term.length <= 3 ? ' $term ' : ' $term');

    final scores = <String, int>{};
    _signs.forEach((theme, signs) {
      var total = 0;
      signs.forEach((term, weight) {
        if (!has(term)) return;
        // "não estou triste", "sem medo" não contam como dor.
        if (theme != 'gratidao' &&
            (clean.contains(' nao estou $term') ||
                clean.contains(' nao tenho $term'))) {
          return;
        }
        total += weight;
      });
      if (total >= 2) scores[theme] = total;
    });
    // "Obrigado" no meio de um desabafo é educação, não é o tema.
    if (scores.length > 1 && (scores['gratidao'] ?? 0) <= 4) {
      scores.remove('gratidao');
    }
    if (scores['feliz'] == null && clean.contains(' infeliz')) {
      scores.remove('gratidao');
    }
    final order = scores.keys.toList()
      ..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    return NeedReading(
      order.take(3).toList(),
      crisis: _crisis.any(has),
      violence: _violence.any(has),
    );
  }
}
