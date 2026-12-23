import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../data/audio/music_service.dart';
import '../../data/audio/narration_service.dart';
import '../../domain/breathing/breathing_session.dart';
import '../oracao/prayer_screen.dart';
import '../shared/ui.dart';

const _mint = Color(0xFFBFEFE0);
const _ink = Color(0xFFF2FBF7);

/// Respire com Deus: um minuto de respiração guiada por uma voz suave.
/// O círculo e as frases seguem a posição do áudio, então nunca se
/// desencontram da voz.
class BreathingScreen extends StatefulWidget {
  /// Começa por esta sessão.
  final String sessionId;

  /// Congela a tela neste segundo, sem áudio (usado nas fotos e testes).
  final double? frozenAt;

  const BreathingScreen({super.key, this.sessionId = 'paz', this.frozenAt});

  @override
  State<BreathingScreen> createState() => _BreathingScreenState();
}

class _BreathingScreenState extends State<BreathingScreen>
    with SingleTickerProviderStateMixin {
  NarrationService get _narration => NarrationService.instance;

  List<BreathingSession> _sessions = const [];
  late String _current = widget.sessionId;
  late final Ticker _ticker;
  final _second = ValueNotifier<double>(0);
  final _paused = ValueNotifier<bool>(false);
  bool _done = false;
  BreathPhase? _lastPhase;

  /// Sem áudio (ex: falha do aparelho) a respiração segue por este relógio.
  final _fallback = Stopwatch();

  BreathingSession? get _session =>
      _sessions.where((s) => s.id == _current).firstOrNull;
  String get _audioId => 'respire:$_current';

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _narration.onFinished = (id) {
      if (mounted && id == _audioId) _finish();
    };
    unawaited(_load());
  }

  Future<void> _load() async {
    final raw = await rootBundle.loadString('assets/respire.json');
    if (!mounted) return;
    setState(() => _sessions = [
          for (final s in jsonDecode(raw) as List)
            BreathingSession.fromJson(s as Map<String, dynamic>),
        ]);
    if (widget.frozenAt != null) {
      _second.value = widget.frozenAt!;
      final session = _session;
      if (session != null &&
          widget.frozenAt! >= session.endFor(_narration.voice.value)) {
        setState(() => _done = true);
      }
      return;
    }
    await _start(_current);
  }

  Future<void> _start(String id) async {
    _ticker.stop();
    _fallback
      ..stop()
      ..reset();
    await _narration.stop();
    await MusicService.instance.stop();
    if (!mounted) return;
    setState(() {
      _current = id;
      _done = false;
    });
    _second.value = 0;
    _paused.value = false;
    _lastPhase = null;
    final session = _session;
    if (session == null) return;
    await _narration.playBreathing(session.id, session.title);
    if (!mounted || _current != id) return;
    if (_narration.speaking.value != _audioId) _fallback.start();
    if (!_ticker.isActive) unawaited(_ticker.start());
  }

  void _tick(Duration _) {
    final session = _session;
    if (session == null || _done) return;
    final audio = _narration.positionOf(_audioId);
    final second = audio ?? _fallback.elapsedMilliseconds / 1000;
    if (audio != null) {
      // A pausa também pode vir da notificação do celular.
      _paused.value = _narration.paused;
    }
    _second.value = second;
    final voice = _narration.voice.value;
    final phase = session.momentAt(second, voice).phase;
    if (phase != _lastPhase) {
      _lastPhase = phase;
      // Um toque leve em cada mudança: dá para fazer de olhos fechados.
      if (phase == BreathPhase.inhale || phase == BreathPhase.exhale) {
        unawaited(HapticFeedback.lightImpact());
      }
    }
    if (audio == null && second >= session.endFor(voice)) _finish();
  }

  void _finish() {
    _ticker.stop();
    _fallback.stop();
    setState(() => _done = true);
  }

  void _togglePause() {
    final pausing = !_paused.value;
    _paused.value = pausing;
    if (_narration.speaking.value == _audioId) {
      pausing ? unawaited(_narration.pause()) : _narration.resume();
    } else {
      pausing ? _fallback.stop() : _fallback.start();
    }
  }

  Future<void> _chooseVoice() async {
    final before = _narration.voice.value;
    await showVoicePicker(context);
    if (mounted && _narration.voice.value != before) await _start(_current);
  }

  @override
  void dispose() {
    _narration.onFinished = null;
    unawaited(_narration.stop());
    _ticker.dispose();
    _second.dispose();
    _paused.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A1A20), Color(0xFF0F3534), Color(0xFF17504A)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: _ink,
          title: const Text('Respire com Deus',
              style: TextStyle(
                  color: _ink, fontSize: 18, fontWeight: FontWeight.w700)),
          actions: [
            IconButton(
              tooltip: 'Escolher a voz',
              icon: const Icon(Icons.record_voice_over_outlined),
              onPressed: _chooseVoice,
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          top: false,
          child: session == null
              ? const SizedBox.shrink()
              : Column(
                  children: [
                    _SessionChips(
                      sessions: _sessions,
                      current: _current,
                      onPick: (id) => unawaited(_start(id)),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 700),
                        child: _done
                            ? _Ending(
                                key: const ValueKey('fim'),
                                session: session,
                                onAgain: () => unawaited(_start(_current)),
                              )
                            : _Guide(
                                key: ValueKey(session.id),
                                session: session,
                                second: _second,
                                paused: _paused,
                                onTogglePause: _togglePause,
                              ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _SessionChips extends StatefulWidget {
  final List<BreathingSession> sessions;
  final String current;
  final void Function(String id) onPick;
  const _SessionChips(
      {required this.sessions, required this.current, required this.onPick});

  @override
  State<_SessionChips> createState() => _SessionChipsState();
}

class _SessionChipsState extends State<_SessionChips> {
  final _selected = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_SessionChips old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _reveal();
  }

  /// Traz a sessão escolhida para dentro da tela.
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _selected.currentContext;
        if (!mounted || target == null) return;
        unawaited(Scrollable.ensureVisible(target,
            alignment: .5, duration: const Duration(milliseconds: 350)));
      });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
        child: Row(
          children: [
            for (final s in widget.sessions)
              Padding(
                key: s.id == widget.current ? _selected : null,
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  selected: s.id == widget.current,
                  backgroundColor: Colors.white.withOpacity(.06),
                  selectedColor: _mint,
                  side: BorderSide(color: Colors.white.withOpacity(.12)),
                  label: Text(s.title),
                  labelStyle: TextStyle(
                      fontFamily: 'Manrope',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: s.id == widget.current
                          ? const Color(0xFF0F3534)
                          : _ink.withOpacity(.85)),
                  onSelected: (_) => widget.onPick(s.id),
                ),
              ),
          ],
        ),
      );
}

class _Guide extends StatelessWidget {
  final BreathingSession session;
  final ValueNotifier<double> second;
  final ValueNotifier<bool> paused;
  final VoidCallback onTogglePause;

  const _Guide({
    super.key,
    required this.session,
    required this.second,
    required this.paused,
    required this.onTogglePause,
  });

  @override
  Widget build(BuildContext context) {
    final voice = NarrationService.instance.voice.value;
    return LayoutBuilder(
      builder: (context, box) {
        // O círculo cede espaço: a frase sempre tem lugar reservado.
        final phraseHeight = math.min(box.maxHeight * .26,
            MediaQuery.textScalerOf(context).scale(120));
        final circle = math
            .min(box.maxWidth - 40, box.maxHeight - phraseHeight - 116)
            .clamp(120.0, 360.0)
            .toDouble();
        return ValueListenableBuilder<double>(
          valueListenable: second,
          builder: (context, now, _) {
            final moment = session.momentAt(now, voice);
            final text = session.textFor(moment);
            final label = switch (moment.phase) {
              BreathPhase.inhale => 'Inspire',
              BreathPhase.hold => 'Segure',
              BreathPhase.exhale => 'Solte',
              _ => '',
            };
            final breathing = (now - session.startFor(voice)) /
                session.breathingSeconds;
            return Column(
              children: [
                const Spacer(),
                SizedBox.square(
                  dimension: circle,
                  child: CustomPaint(
                    painter: _BreathPainter(
                      fullness: moment.fullness,
                      progress: breathing.clamp(0, 1).toDouble(),
                      drift: now,
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        child: Text(
                          label,
                          key: ValueKey(label),
                          textScaler: MediaQuery.textScalerOf(context)
                              .clamp(maxScaleFactor: 1.3),
                          style: TextStyle(
                              color: const Color(0xFF0D3331),
                              fontSize: circle * .085,
                              letterSpacing: -.3,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                SizedBox(
                  height: phraseHeight,
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 600),
                      // Se a letra do celular for enorme, a frase encolhe
                      // em vez de ser cortada.
                      child: FittedBox(
                        key: ValueKey(text),
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: box.maxWidth - 64,
                          child: Text(
                            text,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: _ink,
                                fontSize: 21,
                                height: 1.4,
                                fontWeight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ValueListenableBuilder<bool>(
                  valueListenable: paused,
                  builder: (_, isPaused, __) => IconButton(
                    tooltip: isPaused ? 'Continuar' : 'Pausar',
                    iconSize: 32,
                    padding: const EdgeInsets.all(14),
                    style: IconButton.styleFrom(
                        foregroundColor: _ink,
                        backgroundColor: Colors.white.withOpacity(.10)),
                    onPressed: onTogglePause,
                    icon: Icon(isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            );
          },
        );
      },
    );
  }
}

/// Halo que enche e esvazia, com o minuto correndo em volta.
class _BreathPainter extends CustomPainter {
  final double fullness;
  final double progress;
  final double drift;
  const _BreathPainter(
      {required this.fullness, required this.progress, required this.drift});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final max = size.shortestSide / 2;
    final track = max - 3;

    // Movimento quase imperceptível para o círculo nunca parecer parado.
    final alive = math.sin(drift * 1.3) * .008;
    final core = max * (.42 + .30 * fullness + alive);

    for (var i = 3; i >= 1; i--) {
      final radius = core + max * i * (.035 + .045 * fullness);
      canvas.drawCircle(center, math.min(radius, track - 4),
          Paint()..color = _mint.withOpacity(.05 + .035 * (3 - i)));
    }
    canvas.drawCircle(
      center,
      core,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.25, -.35),
          radius: 1.1,
          colors: [Color(0xFFE4FBF2), Color(0xFFA5DCCB), Color(0xFF5FAE9D)],
        ).createShader(Rect.fromCircle(center: center, radius: core)),
    );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = Colors.white.withOpacity(.10);
    canvas.drawCircle(center, track, line);
    if (progress > 0) {
      canvas.drawArc(Rect.fromCircle(center: center, radius: track),
          -math.pi / 2, 2 * math.pi * progress, false, line..color = _mint);
    }
  }

  @override
  bool shouldRepaint(_BreathPainter old) =>
      old.fullness != fullness ||
      old.progress != progress ||
      old.drift != drift;
}

class _Ending extends StatelessWidget {
  final BreathingSession session;
  final VoidCallback onAgain;
  const _Ending({super.key, required this.session, required this.onAgain});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight - 36),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(height: 8),
                Column(
                  children: [
                    const Icon(Icons.spa_outlined, size: 44, color: _mint),
                    const SizedBox(height: 24),
                    Text('“${session.verse}”',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: _ink,
                            fontSize: 26,
                            height: 1.35,
                            letterSpacing: -.4,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 14),
                    Text(session.reference,
                        style: const TextStyle(
                            color: _mint, fontWeight: FontWeight.w700)),
                  ],
                ),
                Column(
                  children: [
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: _mint,
                            foregroundColor: const Color(0xFF0D3331)),
                        onPressed: onAgain,
                        child: const Text('Respirar mais um minuto'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: _ink,
                            side: BorderSide(
                                color: Colors.white.withOpacity(.28))),
                        onPressed: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute<void>(
                                builder: (_) => PrayerScreen(
                                    morning: DateTime.now().hour < 15,
                                    themeIds: [session.theme]))),
                        child: const Text('Fazer uma oração'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Se a angústia estiver muito forte, você não precisa '
                      'passar por isso sem ajuda. Ligue 188 (CVV): é de '
                      'graça, 24 horas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: _ink.withOpacity(.75),
                          fontSize: 13.5,
                          height: 1.5),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}
