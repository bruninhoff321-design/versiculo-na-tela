/// Palavras de conforto por tema: mensagens próprias do app e as
/// referências das falas de Jesus (o texto vem da Bíblia embarcada).
class ComfortWords {
  final Map<String, List<String>> messages;
  final Map<String, List<String>> jesus;

  const ComfortWords({required this.messages, required this.jesus});

  const ComfortWords.empty()
      : messages = const {},
        jesus = const {};

  factory ComfortWords.fromJson(Map<String, dynamic> json) {
    Map<String, List<String>> read(String key) => {
          for (final e in ((json[key] as Map<String, dynamic>?) ?? const {})
              .entries)
            e.key: (e.value as List).whereType<String>().toList(),
        };
    return ComfortWords(messages: read('mensagens'), jesus: read('jesus'));
  }
}
