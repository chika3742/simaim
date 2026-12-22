import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';
import 'package:material_ui/material_ui.dart';

import 'preview.dart';

// Technical check: plays a chart's track and draws its tap notes the way MajdataView does.
// Run from the project root (MajdataView and MajdataEdit cloned there):
//   fvm flutter run --profile -d macos --dart-define=MAJDATA_DIR=$PWD --dart-define=CHART_DIR=/path/to/chart
// CHART_DIR holds majdata.json written by MajdataEdit and track.mp3 or track.ogg.
const majdataDir = String.fromEnvironment('MAJDATA_DIR');
const chartDir = String.fromEnvironment('CHART_DIR');

/// MajdataEdit's default note speed setting (EditorSetting.playSpeed).
const noteSpeedSetting = 7.5;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (majdataDir.isEmpty || chartDir.isEmpty) {
    throw StateError('Pass --dart-define=MAJDATA_DIR=... and --dart-define=CHART_DIR=...');
  }
  await SoLoud.instance.init(bufferSize: 1024);
  final ogg = File('$chartDir/track.ogg');
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: PreviewPage(
        taps: parseTaps(
          await File('$chartDir/majdata.json').readAsString(),
          noteSpeedFromSetting(noteSpeedSetting),
        ),
        images: {
          for (final name in ['tap', 'tap_each', 'tap_break', 'outline'])
            name: await _image('$majdataDir/MajdataView/Skin/$name.png'),
          for (final name in ['Normal', 'Each', 'Break'])
            name: await _image('$majdataDir/MajdataView/Assets/Sprite/$name.png'),
        },
        track: await SoLoud.instance.loadFile(
          await ogg.exists() ? ogg.path : '$chartDir/track.mp3',
        ),
        answer: await SoLoud.instance.loadFile('$majdataDir/MajdataEdit/SFX/answer.wav'),
      ),
    ),
  );
}

Future<ui.Image> _image(String path) async => decodeImageFromList(await File(path).readAsBytes());

class PreviewPage extends StatefulWidget {
  const PreviewPage({
    super.key,
    required this.taps,
    required this.images,
    required this.track,
    required this.answer,
  });

  final List<TapNote> taps;
  final Map<String, ui.Image> images;
  final AudioSource track;
  final AudioSource answer;

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> with SingleTickerProviderStateMixin {
  final _soloud = SoLoud.instance;
  late SoundHandle _handle = _soloud.play(widget.track, paused: true);
  late final Ticker _ticker;
  final _clock = AudioClock();
  final _time = ValueNotifier(0.0);
  late final _painter = TapPainter(widget.taps, _time, widget.images);

  var _speed = 1.0;

  /// Seconds the picture is drawn later than the audio clock.
  var _offset = 0.0;
  var _nextAnswer = 0;
  final _pendingAnswers = <SoundHandle>[];

  /// Set after a pause or a seek: the next frame takes the engine's position as it is.
  var _resync = false;

  // Measurements, shown once a second.
  var _frames = 0;
  var _maxError = 0.0;
  var _worstFrameMs = 0.0;
  var _slowFrames = 0;
  var _statsSince = 0;
  var _stats = '';

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _ticker.dispose();
    _soloud.stop(_handle);
    _time.dispose();
    super.dispose();
  }

  double get _reported => _soloud.getPosition(_handle).inMicroseconds / 1e6;

  bool get _playing => !_soloud.getPause(_handle);

  void _onTick(Duration elapsed) {
    if (!_soloud.getIsValidVoiceHandle(_handle)) {
      _handle = _soloud.play(widget.track, paused: true); // the track ended
      _soloud.setRelativePlaySpeed(_handle, _speed);
      _nextAnswer = 0;
    }
    // The frame's vsync time: evenly spaced, unlike a stopwatch read when the callback runs.
    final micros = elapsed.inMicroseconds;
    if (_resync) {
      _clock.reset(_reported, micros);
      _resync = false;
    }
    if (_clock.speed != _speed) _clock.setSpeed(_speed, micros);
    final double t;
    if (_playing) {
      final error = _clock.sync(_reported, micros);
      if (error.abs() <= 0.1) _maxError = math.max(_maxError, error.abs());
      t = _clock.now(micros);
      _scheduleAnswers();
    } else {
      t = _reported;
      _clock.reset(t, micros);
    }
    _time.value = t - _offset;

    _frames++;
    if (micros - _statsSince >= 1000000) {
      setState(() {
        _stats =
            '${t.toStringAsFixed(3)} s   speed x$_speed   offset ${(_offset * 1000).round()} ms\n'
            'fps $_frames   worst frame ${_worstFrameMs.toStringAsFixed(1)} ms   '
            'frames over 16.7 ms: $_slowFrames\n'
            'clock vs engine: max ${(_maxError * 1000).toStringAsFixed(1)} ms   taps ${widget.taps.length}\n'
            'Space: play/pause   Left/Right: seek 5 s   Up/Down: speed   [ ]: offset 5 ms';
      });
      _frames = 0;
      _maxError = 0;
      _worstFrameMs = 0;
      _slowFrames = 0;
      _statsSince = micros;
    }
  }

  void _onTimings(List<ui.FrameTiming> timings) {
    for (final timing in timings) {
      final ms = timing.totalSpan.inMicroseconds / 1000;
      _worstFrameMs = math.max(_worstFrameMs, ms);
      if (ms > 1000 / 60) _slowFrames++;
    }
  }

  /// Schedules the answer sound of the taps in the next 0.1 s on the engine's clock,
  /// so each starts on its exact sample instead of at the next frame and mix buffer.
  void _scheduleAnswers() {
    final taps = widget.taps;
    _pendingAnswers.removeWhere((handle) => !_soloud.getIsValidVoiceHandle(handle));
    // Both clocks move once per mix: read them between the same two mixes.
    double position;
    Duration engineNow;
    do {
      position = _reported;
      engineNow = _soloud.getEngineTime();
    } while (_reported != position);
    while (_nextAnswer < taps.length && taps[_nextAnswer].time < position + 0.1 * _speed) {
      final time = taps[_nextAnswer].time;
      // Taps passed while no frame came (e.g. a window switch) are skipped, not played all at once.
      if (time >= position) {
        final delay = Duration(microseconds: ((time - position) / _speed * 1e6).round());
        _pendingAnswers.add(_soloud.playScheduled(widget.answer, engineNow + delay));
      }
      while (_nextAnswer < taps.length && taps[_nextAnswer].time == time) {
        _nextAnswer++; // one sound for all the taps of a timing
      }
    }
  }

  /// Drops the answer sounds scheduled for the old position or speed.
  void _rescheduleAnswers() {
    for (final handle in _pendingAnswers) {
      _soloud.stop(handle);
    }
    _pendingAnswers.clear();
    _nextAnswer = firstTapAtOrAfter(widget.taps, _reported);
  }

  void _togglePause() {
    _soloud.setPause(_handle, _playing);
    _resync = true;
    _rescheduleAnswers();
  }

  Future<void> _seekBy(double seconds) async {
    final to = math.max(0.0, _reported + seconds);
    await _soloud.seek(_handle, Duration(microseconds: (to * 1e6).round()));
    _resync = true; // not `to`: the audio has moved on while the seek was awaited
    _rescheduleAnswers();
  }

  void _changeSpeed(double delta) {
    _speed = (_speed + delta).clamp(0.25, 2.0);
    _soloud.setRelativePlaySpeed(_handle, _speed); // the clock follows on the next frame
    _rescheduleAnswers();
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): _togglePause,
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _seekBy(-5),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _seekBy(5),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _changeSpeed(0.25),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _changeSpeed(-0.25),
        const SingleActivator(LogicalKeyboardKey.bracketLeft): () => _offset -= 0.005,
        const SingleActivator(LogicalKeyboardKey.bracketRight): () => _offset += 0.005,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: RepaintBoundary(child: CustomPaint(painter: _painter)),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  _stats,
                  style: const TextStyle(
                    color: Color(0xFFFFFFFF),
                    fontSize: 12,
                    fontFeatures: [ui.FontFeature.tabularFigures()],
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
