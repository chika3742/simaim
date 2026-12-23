import "../constants.dart";
import "../models/errors.dart";
import "../models/notes.dart";
import "../result.dart";
import "parse_length.dart";

typedef NoteParseResult = ({Note? note, List<ChartParseError> errors});

NoteParseResult parseNote(String text, double? bpm) {
  final parser = _NoteParser(bpm: bpm);
  final note = parser.parse(text);
  return (note: note, errors: parser.errors.toList());
}

typedef NoteMatchSegments = ({
  String touchArea,
  String button,
  String modifiers,
  String? length,
  String? closing,
  String trailingModifiers,
});

class _NoteParser {
  final double? bpm;

  new({required this.bpm});

  final errors = <ChartParseError>{};

  static final _notePattern = RegExp(r"^([A-E]?)(\d?)([^\[]*)(?:\[([^\]]*)(\]?))?(.*)$");
  static final _starPattern = RegExp(r"\$+");
  static final _slidePattern = RegExp(r"^(\d?)([^\[\-^v<>Vpqszw]*)([\-^v<>Vpqszw].*)$");
  static final _slidePartPattern = RegExp(
    r"(V\d|pp|qq|[-^v<>pqszw])(\d)(b?)(?:\[([^\]]*)(\]?))?(b?)",
  );

  Note? parse(String text) {
    errors.clear();

    final match = _notePattern.firstMatch(text);
    if (match == null) {
      return null;
    }
    final NoteMatchSegments segments = (
      touchArea: match.group(1)!,
      button: match.group(2)!,
      modifiers: match.group(3)!,
      length: match.group(4),
      closing: match.group(5),
      trailingModifiers: match.group(6)!,
    );

    final isTouch = segments.touchArea.isNotEmpty;
    final isHold = segments.modifiers.contains("h");

    if (_slidePattern.firstMatch(text) case final slideMatch?) {
      // return _parseSlide(segments, slideMatch);
    }

    _checkModifiers(segments.trailingModifiers, "");

    return switch ((isTouch, isHold)) {
      (false, false) => _parseTap(segments),
      (false, true) => _parseHold(segments),
      (true, false) => _parseTouch(segments),
      (true, true) => _parseTouchHold(segments),
    };
  }

  bool _isBreak(NoteMatchSegments segments) => segments.modifiers.contains("b");
  bool _isEx(NoteMatchSegments segments) => segments.modifiers.contains("x");
  bool _isFirework(NoteMatchSegments segments) => segments.modifiers.contains("f");

  // parse note types

  Tap? _parseTap(NoteMatchSegments segments) {
    final TapShape? shape = switch (_starPattern
        .allMatches(segments.modifiers)
        .map((m) => m[0])
        .toList()) {
      [] => .normal,
      [r"$"] => .star,
      [r"$$"] => .rotatingStar,
      _ => null,
    };
    if (shape == null) {
      _addError("Invalid star shape decoration for the TAP.");
    }
    _checkModifiers(segments.modifiers.replaceAll(_starPattern, ""), "bx");
    if (segments.length != null) {
      _addError("TAP cannot have a length.");
    }
    final button = _parseButton(segments.button);
    if (button == null) {
      return null;
    }

    return Tap(
      button: button,
      isBreak: _isBreak(segments),
      isEx: _isEx(segments),
      shape: shape ?? .normal,
    );
  }

  Hold? _parseHold(NoteMatchSegments segments) {
    _checkModifiers(segments.modifiers, "hbx");
    final button = _parseButton(segments.button);
    if (button == null) {
      return null;
    }

    return Hold(
      button: button,
      duration: _parseDuration(segments),
      isBreak: _isBreak(segments),
      isEx: _isEx(segments),
    );
  }

  Touch? _parseTouch(NoteMatchSegments segments) {
    _checkModifiers(segments.modifiers, "f");
    if (segments.length != null) {
      _addError(
        "TOUCH cannot have a length. If you want to make this TOUCH HOLD, add a 'h' before '${segments.length}'.",
      );
    }

    final sensor = _parseSensor(segments);
    if (sensor == null) {
      return null;
    }
    return Touch(sensor: sensor, isFirework: _isFirework(segments));
  }

  TouchHold? _parseTouchHold(NoteMatchSegments segments) {
    _checkModifiers(segments.modifiers, "hf");
    final sensor = _parseSensor(segments);
    if (sensor == null) {
      return null;
    }

    final duration = _parseDuration(segments);
    return TouchHold(sensor: sensor, duration: duration, isFirework: _isFirework(segments));
  }

  // component parser

  int? _parseButton(String number) {
    final parsed = int.tryParse(number);
    if (parsed == null) {
      _addError("Must be a valid button number.");
      return null;
    }
    if (parsed < minButtonNumber || parsed > maxButtonNumber) {
      _addError("Button number '$parsed' is not valid.");
      return null;
    }
    return parsed;
  }

  Sensor? _parseSensor(NoteMatchSegments segments) {
    final SensorArea? sensorArea = switch (segments.touchArea) {
      "A" => .a,
      "B" => .b,
      "C" => .c,
      "D" => .d,
      "E" => .e,
      _ => null,
    };
    if (sensorArea == null) {
      _addError("Invalid TOUCH sensor area.");
      return null;
    }

    final number = sensorArea == .c && segments.button.isEmpty ? 1 : int.tryParse(segments.button);
    if (number == null) {
      _addError("Must be a valid TOUCH area number.");
      return null;
    }
    if (number < minButtonNumber ||
        number > (sensorArea == .c ? maxCTouchSensorNumber : maxButtonNumber)) {
      _addError("TOUCH area number '$number' is not valid.");
      return null;
    }

    return (area: sensorArea, number: sensorArea == .c ? 1 : number);
  }

  double _parseDuration(NoteMatchSegments segments) {
    final length = segments.length;
    if (length == null) {
      return 0;
    }
    if (segments.closing != "]") {
      errors.add(.new(message: "']' is expected."));
    }
    switch (parseLength(length, bpm)) {
      case Ok(:final value):
        return value.duration;
      case Err(:final error):
        errors.add(error);
        return 0;
    }
  }

  void _addError(String message) {
    errors.add(.new(message: message));
  }

  void _checkModifiers(String modifiers, String allowed) {
    var rest = modifiers;
    for (final c in allowed.split("")) {
      rest = rest.replaceFirst(c, "");
    }
    if (rest.isNotEmpty) {
      errors.add(.new(message: "Unexpected modifier '$rest'."));
    }
  }
}
