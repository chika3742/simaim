sealed class Note {
  const new();
}

enum TapShape { normal, star, rotatingStar }

enum SensorArea { a, b, c, d, e }

/// [number] is always 1 for C.
typedef Sensor = ({SensorArea area, int number});

final class Tap extends Note {
  final int button;
  final bool isBreak;
  final bool isEx;
  final TapShape shape;

  const new({required this.button, required this.isBreak, required this.isEx, required this.shape});

  @override
  bool operator ==(Object other) =>
      other is Tap &&
      button == other.button &&
      isBreak == other.isBreak &&
      isEx == other.isEx &&
      shape == other.shape;

  @override
  int get hashCode => Object.hash(button, isBreak, isEx, shape);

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

final class Hold extends Note {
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
  bool operator ==(Object other) =>
      other is Hold &&
      button == other.button &&
      duration == other.duration &&
      isBreak == other.isBreak &&
      isEx == other.isEx;

  @override
  int get hashCode => Object.hash(button, duration, isBreak, isEx);

  @override
  String toString() => "${button}h${isBreak ? "b" : ""}${isEx ? "x" : ""}[#$duration]";
}

final class Touch extends Note {
  final Sensor sensor;
  final bool isFirework;

  const new({required this.sensor, required this.isFirework});

  @override
  bool operator ==(Object other) =>
      other is Touch && sensor == other.sensor && isFirework == other.isFirework;

  @override
  int get hashCode => Object.hash(sensor, isFirework);

  @override
  String toString() => "${sensor.area.name.toUpperCase()}${sensor.number}${isFirework ? "f" : ""}";
}

final class TouchHold extends Note {
  final Sensor sensor;
  final double duration;
  final bool isFirework;

  const new({required this.sensor, required this.duration, required this.isFirework});

  @override
  bool operator ==(Object other) =>
      other is TouchHold &&
      sensor == other.sensor &&
      duration == other.duration &&
      isFirework == other.isFirework;

  @override
  int get hashCode => Object.hash(sensor, duration, isFirework);

  @override
  String toString() =>
      "${sensor.area.name.toUpperCase()}${sensor.number}h${isFirework ? "f" : ""}[#$duration]";
}
