import 'dart:async' show unawaited;

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'narration_service.dart';
import 'prayer_audio_player.dart';

/// Uma música instrumental do app. Todas foram compostas e geradas para o
/// Bíblia e Oração: não têm direitos autorais de terceiros.
class MusicTrack {
  final String id;
  final String title;
  final String description;
  final String asset;

  const MusicTrack(this.id, this.title, this.description, this.asset);
}

const kMusicTracks = <MusicTrack>[
  MusicTrack('amanhecer', 'Amanhecer', 'Piano suave para começar o dia',
      'assets/musicas/amanhecer.mp3'),
  MusicTrack('aguas', 'Águas Tranquilas', 'Para orar e meditar na Palavra',
      'assets/musicas/aguas_tranquilas.mp3'),
  MusicTrack('esperanca', 'Esperança', 'Piano leve e animador',
      'assets/musicas/esperanca.mp3'),
  MusicTrack('presenca', 'Presença', 'Fundo calmo para momentos de oração',
      'assets/musicas/presenca.mp3'),
  MusicTrack('descanso', 'Descanso', 'Bem lenta, para dormir em paz',
      'assets/musicas/descanso.mp3'),
];

/// Toca as músicas usando o mesmo player da oração (o Android só permite um
/// player com controles na notificação).
class MusicService {
  MusicService._();
  static final MusicService instance = MusicService._();

  AudioPlayer get _player => PrayerAudioPlayer.instance.player;

  /// Música tocando agora (nula quando parado).
  final ValueNotifier<String?> current = ValueNotifier<String?>(null);
  String? _loaded;

  MusicTrack trackById(String id) =>
      kMusicTracks.firstWhere((t) => t.id == id, orElse: () => kMusicTracks.first);

  /// Toca (ou pausa, se já estiver tocando) uma música em repetição.
  Future<void> toggle(String id, {double volume = 1.0}) async {
    if (current.value == id && _player.playing) {
      await _player.pause();
      current.value = null;
      return;
    }
    await play(id, volume: volume);
  }

  Future<void> play(String id, {double volume = 1.0}) async {
    final track = trackById(id);
    await NarrationService.instance.stop();
    try {
      await _player.setSpeed(1);
      if (_loaded != track.id) {
        await _player.setAudioSource(AudioSource.asset(
          track.asset,
          tag: MediaItem(
            id: 'musica-${track.id}',
            album: 'Bíblia e Oração',
            title: track.title,
            artist: 'Bíblia e Oração',
          ),
        ));
        _loaded = track.id;
      }
      await _player.setLoopMode(LoopMode.one);
      await _player.setVolume(volume);
      current.value = track.id;
      unawaited(_player.play());
    } catch (error) {
      debugPrint('Não foi possível tocar a música: $error');
      current.value = null;
    }
  }

  /// A narração vai usar o player: a música carregada deixa de valer.
  void release() {
    _loaded = null;
    current.value = null;
  }

  Future<void> setVolume(double volume) async {
    try {
      await _player.setVolume(volume);
    } catch (_) {}
  }

  Future<void> stop() async {
    if (current.value == null) return;
    try {
      await _player.pause();
    } catch (_) {}
    current.value = null;
  }
}
