import 'package:just_audio/just_audio.dart';

/// Player único do app (músicas e narração). Continua ativo quando a tela é
/// fechada, para a notificação de mídia manter pausa e reprodução.
class PrayerAudioPlayer {
  PrayerAudioPlayer._();

  static final PrayerAudioPlayer instance = PrayerAudioPlayer._();
  final AudioPlayer player = AudioPlayer();
}
