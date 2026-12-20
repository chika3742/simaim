import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A tap note read from majdata.json.
class TapNote {
  const TapNote(
    this.time,
    this.position,
    this.speed, {
    this.isEach = false,
    this.isBreak = false,
  });

  /// Judge time in seconds of audio, `&first` included.
  final double time;

  /// Button 1-8.
  final int position;

  /// World units per second of audio.
  final double speed;
  final bool isEach;
  final bool isBreak;
}

/// The note speed MajdataView computes from MajdataEdit's setting (HttpHandler.cs).
double noteSpeedFromSetting(double setting) =>
    107.25 / (71.4184491 * math.pow(setting + 0.9975, -0.985558604));

/// Reads the tap notes of majdata.json, sorted by time. Other note types are skipped.
List<TapNote> parseTaps(String json, double noteSpeed) {
  final taps = <TapNote>[];
  final data = jsonDecode(json) as Map<String, dynamic>;
  for (final timing in data['timingList'] as List) {
    final notes = timing['noteList'] as List;
    for (final note in notes) {
      // 0 = SimaiNoteType.Tap; a forced star ($) is drawn as a star, not a tap.
      if (note['noteType'] != 0 || note['isForceStar'] == true) continue;
      taps.add(TapNote(
        (timing['time'] as num).toDouble(),
        note['startPosition'] as int,
        noteSpeed * (timing['HSpeed'] as num).toDouble(),
        isEach: notes.length > 1,
        isBreak: note['isBreak'] == true,
      ));
    }
  }
  taps.sort((a, b) => a.time.compareTo(b.time));
  return taps;
}

/// Index of the first tap whose time is at or after [time].
int firstTapAtOrAfter(List<TapNote> taps, double time) {
  var lo = 0, hi = taps.length;
  while (lo < hi) {
    final mid = (lo + hi) >> 1;
    if (taps[mid].time < time) {
      lo = mid + 1;
    } else {
      hi = mid;
    }
  }
  return lo;
}

/// Where a tap is drawn [timing] seconds after its judge time (TapBase.cs Update).
/// Null while the note is hidden.
({double distance, double scale, double lineScale, bool showLine})? tapPose(
    double timing, double speed) {
  // Auto play (MajdataEdit's default) judges the note at the judge line and removes it.
  if (timing >= 0) return null;
  final distance = timing * speed + 4.8;
  final scale = distance * 0.4 + 0.51;
  if (scale < 0) return null;
  if (distance < 1.225) {
    return (distance: 1.225, scale: scale, lineScale: 1.225 / 4.8, showLine: scale > 0.3);
  }
  return (distance: distance, scale: 1.0, lineScale: distance / 4.8, showLine: true);
}

/// Unit vector from the centre to button [position], y pointing down (NoteDrop.cs).
Offset buttonDirection(int position) {
  final angle = (position * -2 + 5) * 0.125 * math.pi;
  return Offset(math.cos(angle), -math.sin(angle));
}

/// Audio time for drawing. The engine updates its position only once per mix buffer,
/// so the clock runs on a stopwatch and is pulled toward the reported position.
class AudioClock {
  double _base = 0;
  int _baseMicros = 0;
  double _speed = 1;

  double get speed => _speed;

  double now(int micros) => _base + (micros - _baseMicros) / 1e6 * _speed;

  void reset(double audioTime, int micros) {
    _base = audioTime;
    _baseMicros = micros;
  }

  void setSpeed(double speed, int micros) {
    reset(now(micros), micros);
    _speed = speed;
  }

  /// Corrects the clock with the engine's [reported] position and returns the error it had.
  double sync(double reported, int micros) {
    final error = reported - now(micros);
    if (error.abs() > 0.1) {
      reset(reported, micros); // seeked, or the engine stalled
    } else {
      _base += error * 0.05; // smooth out the buffer-sized steps
    }
    return error;
  }
}

/// Draws the ring and the tap notes at [time] the way MajdataView does.
/// [images] holds the Skin PNGs (tap, tap_each, tap_break, outline) and the
/// Assets/Sprite PNGs of the guide lines (Normal, Each, Break), 100 px = 1 unit.
class TapPainter extends CustomPainter {
  TapPainter(this.taps, this.time, this.images) : super(repaint: time) {
    for (final tap in taps) {
      _maxLead = math.max(_maxLead, 6.075 / tap.speed); // 6.075: distance where scale becomes 0
    }
  }

  final List<TapNote> taps;
  final ValueListenable<double> time;
  final Map<String, ui.Image> images;
  var _maxLead = 0.0;
  final _paint = Paint()..filterQuality = FilterQuality.low;

  /// Orthographic size of the camera in SampleScene.unity.
  static const _halfView = 5.7329645;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 2 / _halfView / 100); // 1 = 1 image pixel
    _sprite(canvas, images['outline']!, Offset.zero, 1);

    final first = firstTapAtOrAfter(taps, t);
    final end = firstTapAtOrAfter(taps, t + _maxLead);
    // Guide lines under the notes; later notes under earlier ones (noteSortOrder).
    for (var i = end - 1; i >= first; i--) {
      final tap = taps[i];
      final pose = tapPose(t - tap.time, tap.speed);
      if (pose == null || !pose.showLine) continue;
      final line = images[tap.isBreak ? 'Break' : tap.isEach ? 'Each' : 'Normal']!;
      _sprite(canvas, line, Offset.zero, pose.lineScale, (22.5 + 45 * (tap.position - 1)) * math.pi / 180);
    }
    for (var i = end - 1; i >= first; i--) {
      final tap = taps[i];
      final pose = tapPose(t - tap.time, tap.speed);
      if (pose == null) continue;
      final image = images[tap.isBreak ? 'tap_break' : tap.isEach ? 'tap_each' : 'tap']!;
      _sprite(canvas, image, buttonDirection(tap.position) * pose.distance * 100, pose.scale);
    }
  }

  void _sprite(Canvas canvas, ui.Image image, Offset center, double scale, [double angle = 0]) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (angle != 0) canvas.rotate(angle);
    canvas.scale(scale);
    canvas.drawImage(image, Offset(-image.width / 2, -image.height / 2), _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(TapPainter oldDelegate) =>
      oldDelegate.taps != taps || oldDelegate.images != images || oldDelegate.time != time;
}
