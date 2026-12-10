import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'prayer_audio_cache.dart';

/// Player único do app (músicas e fundo da oração). Fica ativo quando a tela
/// é fechada, para a notificação de mídia continuar com pausa e reprodução.
///
/// A oração em si é lida ao vivo pela voz do aparelho (ver SpeechService);
/// não geramos mais arquivos de áudio, o que deixava a oração lenta e falhava
/// em vários celulares.
class PrayerAudioPlayer {
  PrayerAudioPlayer._();

  static final PrayerAudioPlayer instance = PrayerAudioPlayer._();
  final AudioPlayer player = AudioPlayer();
  final PrayerAudioCache _cache = const PrayerAudioCache();

  /// Apaga áudios de oração gerados por versões antigas do app.
  Future<({int files, int bytes})> clearGeneratedAudio() async {
    final directory = await getApplicationSupportDirectory();
    return _cache.clear(directory);
  }
}
