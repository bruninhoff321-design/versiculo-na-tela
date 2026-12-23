import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:path_provider/path_provider.dart';

import '../../domain/models/verse.dart';
import '../../domain/prayer/prayer_book.dart';
import 'music_service.dart';
import 'prayer_audio_player.dart';

/// Narração do app, sempre com áudio gravado (nunca a voz do aparelho).
///
/// Orações e palavras de conforto vêm dentro do app. A Bíblia é grande
/// demais para isso: cada capítulo é baixado na primeira vez que a pessoa
/// ouve e fica guardado no celular para tocar sem internet depois.
class NarrationService {
  NarrationService._();
  static final NarrationService instance = NarrationService._();

  static const _baseUrl = String.fromEnvironment(
    'BIBLE_AUDIO_URL',
    defaultValue:
        'https://github.com/bruninhoff321-design/versiculo-na-tela/releases/download',
  );

  AudioPlayer get _player => PrayerAudioPlayer.instance.player;

  /// O que está tocando (ex: "oracao:manha_01", "cap:sal.23", "sal.23.1").
  final ValueNotifier<String?> speaking = ValueNotifier<String?>(null);

  /// O que está sendo baixado agora.
  final ValueNotifier<String?> loading = ValueNotifier<String?>(null);

  /// Trecho (frase ou versículo) que está sendo lido, ou -1.
  final ValueNotifier<int> partIndex = ValueNotifier<int>(-1);

  /// Mensagem para a pessoa quando o áudio não pôde tocar.
  final ValueNotifier<String?> problem = ValueNotifier<String?>(null);

  /// Avisado quando um áudio chega ao fim sozinho.
  void Function(String id)? onFinished;

  /// Voz escolhida: "homem" ou "mulher".
  final ValueNotifier<String> voice = ValueNotifier<String>('homem');

  double speed = 1.0;
  bool _attached = false;
  int _request = 0;
  List<double> _times = const [];

  void _attach() {
    if (_attached) return;
    _attached = true;
    _player.positionStream.listen((position) {
      if (speaking.value == null || _times.isEmpty) return;
      final now = position.inMilliseconds / 1000 + .05;
      var index = -1;
      for (var i = 0; i < _times.length && _times[i] <= now; i++) {
        index = i;
      }
      partIndex.value = index;
    });
    _player.processingStateStream.listen((state) {
      final id = speaking.value;
      if (state != ProcessingState.completed || id == null) return;
      _clear();
      onFinished?.call(id);
    });
  }

  void _clear() {
    speaking.value = null;
    partIndex.value = -1;
    _times = const [];
  }

  MediaItem _tag(String id, String title) => MediaItem(
      id: id, album: 'Bíblia e Oração', title: title, artist: 'Bíblia e Oração');

  Future<void> togglePrayer(Prayer prayer) => _toggle(
        'oracao:${prayer.id}',
        () async {
          final tag = _tag(prayer.id, prayer.title);
          return (
            (prayer.cloud
                ? AudioSource.file(
                    (await _prayerFile(prayer, voice.value)).path,
                    tag: tag)
                : AudioSource.asset(
                    'assets/oracoes/${voice.value}/${prayer.id}.m4a',
                    tag: tag)) as AudioSource,
            prayer.timesFor(voice.value),
          );
        },
      );

  Future<File> _prayerFile(Prayer prayer, String voice) async => _download(
      await _folder('oracoes_audio'), 'conteudo', '$voice-${prayer.id}.m4a');

  /// Baixa antes da hora o áudio das orações de hoje e de amanhã e apaga
  /// os das que já passaram, para o app não crescer.
  Future<void> prepareDailyPrayers(Iterable<Prayer> keep) async {
    final names = {
      for (final p in keep) 'conteudo-${voice.value}-${p.id}.m4a',
    };
    final playing = speaking.value;
    final daily = RegExp(r'-(manha|noite)_\d+\.m4a$');
    await for (final entity in (await _folder('oracoes_audio')).list()) {
      final name = entity.uri.pathSegments.last;
      if (entity is File && daily.hasMatch(name) && !names.contains(name)) {
        final id = name.split('-').last.replaceAll('.m4a', '');
        if (playing != 'oracao:$id') await entity.delete();
      }
    }
    for (final p in keep) {
      if (p.cloud) await _prayerFile(p, voice.value);
    }
  }

  Future<void> toggleComfort(String theme, int index) => _toggle(
        'conforto:$theme.$index',
        () async => (
          AudioSource.asset(
              'assets/conforto/${voice.value}/${theme}_$index.m4a',
              tag: _tag('conforto-$theme-$index', 'Palavra de conforto'))
              as AudioSource,
          const <double>[],
        ),
      );

  /// Respiração guiada: voz, música e ondas num áudio só.
  Future<void> playBreathing(String id, String title) => _toggle(
        'respire:$id',
        () async => (
          AudioSource.asset('assets/respire/${voice.value}/$id.m4a',
              tag: _tag('respire-$id', title)) as AudioSource,
          const <double>[],
        ),
      );

  /// Posição do áudio [id] em segundos, ou nulo se não é ele que toca.
  double? positionOf(String id) => speaking.value == id
      ? _player.position.inMicroseconds / Duration.microsecondsPerSecond
      : null;

  bool get paused => speaking.value != null && !_player.playing;

  Future<void> pause() async {
    if (speaking.value != null) await _player.pause();
  }

  void resume() {
    if (speaking.value != null) unawaited(_player.play());
  }

  Future<void> toggleChapter(String abbr, int chapter, String title) =>
      _toggle('cap:$abbr.$chapter', () async {
        final (file, times) = await _chapterAudio(abbr, chapter);
        return (
          AudioSource.file(file.path, tag: _tag('$abbr.$chapter', title))
              as AudioSource,
          times.length > 1 ? times.sublist(0, times.length - 1) : times,
        );
      });

  /// Toca só um versículo, recortado do áudio do capítulo.
  /// [index] é a posição do versículo dentro do capítulo.
  Future<void> toggleVerse(Verse verse, int index) =>
      _toggle(verse.id, () async {
        final (file, times) = await _chapterAudio(verse.bookAbbr, verse.chapter);
        if (index < 0 || index + 1 >= times.length) {
          throw const _Unavailable();
        }
        Duration at(double s) => Duration(milliseconds: (s * 1000).round());
        final tag = _tag(verse.id, verse.reference);
        return (
          ClippingAudioSource(
            child: AudioSource.uri(Uri.file(file.path), tag: tag),
            start: at(times[index]),
            end: at(times[index + 1]),
            tag: tag,
          ) as AudioSource,
          const <double>[],
        );
      });

  /// Pula para um trecho do que está tocando.
  Future<void> seekToPart(int index) async {
    if (index < 0 || index >= _times.length) return;
    await _player.seek(Duration(milliseconds: (_times[index] * 1000).round()));
  }

  /// Troca a voz; vale a partir do próximo áudio.
  Future<void> setVoice(String value) async {
    if (voice.value == value) return;
    await stop();
    voice.value = value;
  }

  Future<void> setSpeed(double value) async {
    speed = value;
    if (speaking.value != null) await _player.setSpeed(value);
  }

  Future<void> _toggle(
    String id,
    Future<(AudioSource, List<double>)> Function() load,
  ) async {
    if (speaking.value == id || loading.value == id) {
      await stop();
      return;
    }
    await stop();
    _attach();
    final request = _request;
    loading.value = id;
    try {
      final (source, times) = await load();
      if (request != _request) return;
      MusicService.instance.release();
      await _player.setLoopMode(LoopMode.off);
      await _player.setVolume(1);
      await _player.setAudioSource(source);
      await _player.setSpeed(id.startsWith('cap:') ? speed : 1);
      if (request != _request) return;
      _times = times;
      speaking.value = id;
      unawaited(_player.play());
    } on _Unavailable {
      problem.value = id.startsWith('oracao:')
          ? 'O áudio desta oração ainda não está disponível. Você pode ler.'
          : 'O áudio deste capítulo ainda não está disponível.';
    } on IOException {
      problem.value =
          'Conecte-se à internet para baixar este áudio. Depois ele toca offline.';
    } catch (error) {
      debugPrint('Falha na narração: $error');
      problem.value = 'Não foi possível tocar este áudio. Tente de novo.';
    } finally {
      if (request == _request) loading.value = null;
      // Volta a nulo para que o mesmo aviso possa aparecer outra vez.
      problem.value = null;
    }
  }

  Future<void> stop() async {
    _request++;
    loading.value = null;
    if (speaking.value == null) return;
    _clear();
    try {
      await _player.pause();
    } catch (_) {}
  }

  // ---------------- Áudio da Bíblia ----------------

  Future<Directory> _folder([String name = 'biblia_audio']) async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/$name').create(recursive: true);
  }

  /// Áudio do capítulo e o início de cada versículo (o último valor é o fim).
  Future<(File, List<double>)> _chapterAudio(String abbr, int chapter) async {
    final other = voice.value == 'homem' ? 'mulher' : 'homem';
    try {
      return await _chapterIn(voice.value, abbr, chapter);
    } on _Unavailable {
      // Ainda não gravado nesta voz: usa a outra.
      return _chapterIn(other, abbr, chapter);
    }
  }

  Future<(File, List<double>)> _chapterIn(
      String voice, String abbr, int chapter) async {
    final folder = await _folder();
    final tag = 'audio-$voice-$abbr';
    final times = await _download(folder, tag, '$abbr.$chapter.json');
    final audio = await _download(folder, tag, '$abbr.$chapter.m4a');
    final list = jsonDecode(await times.readAsString()) as List;
    return (audio, [for (final t in list) (t as num).toDouble()]);
  }

  Future<File> _download(Directory folder, String tag, String name) async {
    final file = File('${folder.path}/$tag-$name');
    if (await file.exists()) return file;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    final partial = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.part');
    try {
      final request =
          await client.getUrl(Uri.parse('$_baseUrl/$tag/$name'));
      final response =
          await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode == 404) throw const _Unavailable();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      await response
          .timeout(const Duration(seconds: 30))
          .pipe(partial.openWrite());
      return await partial.rename(file.path);
    } on TimeoutException {
      throw const SocketException('tempo esgotado');
    } finally {
      client.close(force: true);
      if (await partial.exists()) await partial.delete();
    }
  }

  /// Apaga os capítulos baixados. Devolve quantos MB foram liberados.
  Future<double> clearDownloads() async {
    await stop();
    final folder = await _folder();
    var bytes = 0;
    await for (final entity in folder.list()) {
      if (entity is File) {
        bytes += await entity.length();
        await entity.delete();
      }
    }
    return bytes / (1024 * 1024);
  }
}

class _Unavailable implements Exception {
  const _Unavailable();
}
