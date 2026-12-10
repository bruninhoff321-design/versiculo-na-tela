import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Leitura em voz alta (orações, versículos e capítulos) com a voz do próprio
/// celular, ao vivo e sem internet. Só uma leitura toca por vez.
class SpeechService {
  SpeechService._();
  static final SpeechService instance = SpeechService._();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  /// Se o celular tem voz em português. Nulo enquanto não sabemos.
  bool? hasPortugueseVoice;

  /// Identificador do que está tocando agora (ex: id do versículo ou
  /// "cap:sal.23"). Nulo quando nada está tocando.
  final ValueNotifier<String?> speaking = ValueNotifier<String?>(null);

  /// Qual trecho está sendo lido agora (para destacar na tela).
  final ValueNotifier<int> partIndex = ValueNotifier<int>(-1);

  Future<void> _init() async {
    if (_ready) return;
    try {
      final available = await _tts.isLanguageAvailable('pt-BR');
      hasPortugueseVoice = available == true || available == 1;
      await _tts.setLanguage('pt-BR');
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setCancelHandler(() => speaking.value = null);
      _tts.setErrorHandler((_) => speaking.value = null);
    } catch (error) {
      debugPrint('Voz do aparelho indisponível: $error');
    }
    _ready = true;
  }

  /// Lê [text]. Se [id] já estiver tocando, para (funciona como botão
  /// liga/desliga).
  Future<void> toggle(String id, String text) => toggleParts(id, [text]);

  /// Lê vários trechos em sequência (o Android limita o tamanho de cada
  /// fala, então textos longos são lidos frase a frase).
  /// Devolve quando a leitura termina ou é interrompida.
  Future<void> toggleParts(String id, List<String> parts) async {
    if (speaking.value == id) {
      await stop();
      return;
    }
    await _init();
    await stop();
    speaking.value = id;
    try {
      for (var i = 0; i < parts.length; i++) {
        if (speaking.value != id) break;
        final part = parts[i].trim();
        if (part.isEmpty) continue;
        partIndex.value = i;
        await _tts.speak(part);
        // Pequena pausa entre as frases deixa a leitura mais natural.
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } catch (error) {
      debugPrint('Não foi possível ler em voz alta: $error');
    } finally {
      if (speaking.value == id) speaking.value = null;
      partIndex.value = -1;
    }
  }

  Future<void> stop() async {
    speaking.value = null;
    partIndex.value = -1;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  /// Divide um texto em frases curtas para a leitura.
  static List<String> sentences(String text) {
    final parts = text
        .split(RegExp(r'(?<=[.!?])\s+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? [text] : parts;
  }
}
