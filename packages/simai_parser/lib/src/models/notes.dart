import "package:equatable/equatable.dart";

sealed class Note {
  const new();
}

enum TapShape { normal, star, rotatingStar }

enum SensorArea { a, b, c, d, e }

/// [number] is always 1 for C.
typedef Sensor = ({SensorArea area, int number});

final class Tap extends Note with Equatable {
  final int button;
  final bool isBreak;
  final bool isEx;
  final TapShape shape;

  const new({
    required this.button,
    required this.isBreak,
    required this.isEx,
    required this.shape,
  });

  @override
  List<Object?> get props => [button, isBreak, isEx, shape];

  @override
  String toString() {
    final star = switch (shape) {
      .normal => "",
      .star => r"$",
      .rotatingStar => r"$$",
    };
    return "$button${isBreak ? "b" : ""}${isEx ? "x" : ""}$star";
  }
}

final class Hold extends Note with Equatable {
  final int button;
  final double duration;
  final bool isBreak;
  final bool isEx;

  const new({
    required this.button,
    required this.duration,
    required this.isBreak,
    required this.isEx,
  });

  @override
  List<Object?> get props => [button, duration, isBreak, isEx];

  @override
  String toString() => "${button}h${isBreak ? "b" : ""}${isEx ? "x" : ""}[#$duration]";
}

final class Touch extends Note with Equatable {
  final Sensor sensor;
  final bool isFirework;

  const new({
    required this.sensor,
    required this.isFirework,
  });

  @override
  List<Object?> get props => [sensor, isFirework];

  @override
  String toString() => "${sensor.area.name.toUpperCase()}${sensor.number}${isFirework ? "f" : ""}";
}

final class TouchHold extends Note with Equatable {
  final Sensor sensor;
  final double duration;
  final bool isFirework;

  const new({
    required this.sensor,
    required this.duration,
    required this.isFirework,
  });

  @override
  List<Object?> get props => [sensor, duration, isFirework];

  @override
  String toString() =>
      "${sensor.area.name.toUpperCase()}${sensor.number}h${isFirework ? "f" : ""}[#$duration]";
}

/// Type of the start point of SLIDE notes.
enum SlideHead {
  /// normal slide
  star,

  /// e.g. `1@-4[8:3]`
  tap,

  /// e.g. `1?-4[8:3]`
  fadeInOnly,

  /// e.g. `1!-4[8:3]`
  hidden,
}

enum SlideShape {
  /// `-`
  straight,

  /// `>`, `<` or `^`, depending on the start button
  clockwise,

  /// `>`, `<` or `^`, depending on the start button
  counterclockwise,

  v,
  p,
  q,
  s,
  z,
  pp,
  qq,

  /// `w`
  wifi,
}

typedef SlidePart = ({SlideShape shape, int end});
typedef SlidePartWithDuration = ({SlideShape shape, int end, double duration});

sealed class SlideTrack {
  final double wait;
  final bool isBreak;

  const new({
    required this.wait,
    required this.isBreak,
  });
}

final class SlideTrackWithOverallDuration extends SlideTrack with Equatable {
  final List<SlidePart> parts;
  final double duration;

  const new({
    required super.wait,
    required super.isBreak,
    required this.parts,
    required this.duration,
  });

  @override
  List<Object?> get props => [wait, isBreak, parts, duration];
}

final class SlideTrackWithSeparatedDurations extends SlideTrack with Equatable {
  final List<SlidePartWithDuration> parts;

  const new({
    required super.wait,
    required super.isBreak,
    required this.parts,
  });

  @override
  List<Object?> get props => [wait, isBreak, parts];
}

final class Slide extends Note with Equatable {
  final int button;
  final bool isBreak;
  final bool isEx;
  final SlideHead head;
  final List<SlideTrack> tracks;

  const new({
    required this.button,
    required this.isBreak,
    required this.isEx,
    required this.head,
    required this.tracks,
  });

  @override
  List<Object?> get props => [button, isBreak, isEx, head, tracks];
}
