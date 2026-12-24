import "dart:math";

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

typedef _NoteMatchSegments = ({
  String touchArea,
  String button,
  String modifiers,
  String? length,
  String? closing,
  String trailingModifiers,
});

typedef _SlideMatchSegments = ({
  String headButton,
  String headModifiers,
  String rest,
});

typedef _SlidePartMatchSegments = ({
  String shape,
  String endButton,
  String leadingModifier,
  String? length,
  String? closing,
  String trailingModifier,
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
  static final _slideHeadTypePattern = RegExp(r"[@?!]");

  Note? parse(String text) {
    errors.clear();

    if (_slidePattern.firstMatch(text) case final slideMatch?) {
      final _SlideMatchSegments segments = (
        headButton: slideMatch.group(1)!,
        headModifiers: slideMatch.group(2)!,
        rest: slideMatch.group(3)!,
      );
      return _parseSlide(segments);
    }

    final match = _notePattern.firstMatch(text);
    if (match == null) {
      return null;
    }
    final _NoteMatchSegments segments = (
      touchArea: match.group(1)!,
      button: match.group(2)!,
      modifiers: match.group(3)!,
      length: match.group(4),
      closing: match.group(5),
      trailingModifiers: match.group(6)!,
    );

    final isTouch = segments.touchArea.isNotEmpty;
    final isHold = segments.modifiers.contains("h");

    _checkModifiers(segments.trailingModifiers, "");

    return switch ((isTouch, isHold)) {
      (false, false) => _parseTap(segments),
      (false, true) => _parseHold(segments),
      (true, false) => _parseTouch(segments),
      (true, true) => _parseTouchHold(segments),
    };
  }

  bool _isBreak(String modifiers) => modifiers.contains("b");
  bool _isEx(String modifiers) => modifiers.contains("x");
  bool _isFirework(String modifiers) => modifiers.contains("f");

  // parse note types

  Tap? _parseTap(_NoteMatchSegments segments) {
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
      isBreak: _isBreak(segments.modifiers),
      isEx: _isEx(segments.modifiers),
      shape: shape ?? .normal,
    );
  }

  Hold? _parseHold(_NoteMatchSegments segments) {
    _checkModifiers(segments.modifiers, "hbx");
    final button = _parseButton(segments.button);
    if (button == null) {
      return null;
    }

    return Hold(
      button: button,
      duration: _parseDuration(segments),
      isBreak: _isBreak(segments.modifiers),
      isEx: _isEx(segments.modifiers),
    );
  }

  Touch? _parseTouch(_NoteMatchSegments segments) {
    _checkModifiers(segments.modifiers, "f");
    if (segments.length != null) {
      _addError(
        "TOUCH cannot have a length. If you want to make this TOUCH HOLD, add a 'h' before '[${segments.length}]'.",
      );
    }

    final sensor = _parseSensor(segments);
    if (sensor == null) {
      return null;
    }
    return Touch(sensor: sensor, isFirework: _isFirework(segments.modifiers));
  }

  TouchHold? _parseTouchHold(_NoteMatchSegments segments) {
    _checkModifiers(segments.modifiers, "hf");
    final sensor = _parseSensor(segments);
    if (sensor == null) {
      return null;
    }

    final duration = _parseDuration(segments);
    return TouchHold(
      sensor: sensor,
      duration: duration,
      isFirework: _isFirework(segments.modifiers),
    );
  }

  Slide? _parseSlide(_SlideMatchSegments segments) {
    final headButton = _parseButton(segments.headButton);
    if (headButton == null) {
      return null;
    }

    final headTypeMatch = _slideHeadTypePattern
        .allMatches(segments.headModifiers)
        .map((m) => m[0])
        .toList();
    final SlideHead? headType = switch (headTypeMatch) {
      [] => .star,
      ["@"] => .tap,
      ["?"] => .fadeInOnly,
      ["!"] => .hidden,
      _ => null,
    };
    if (headType == null) {
      _addError("Invalid SLIDE head type modifier.");
    }
    _checkModifiers(segments.headModifiers.replaceAll(_slideHeadTypePattern, ""), "bx");

    final tracks = [
      for (final text in segments.rest.split("*")) ?_parseSlideTrack(text, headButton),
    ];

    return Slide(
      button: headButton,
      isBreak: _isBreak(segments.headModifiers),
      isEx: _isEx(segments.headModifiers),
      head: headType ?? .star,
      tracks: tracks,
    );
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

  Sensor? _parseSensor(_NoteMatchSegments segments) {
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

  double _parseDuration(_NoteMatchSegments segments) {
    final length = segments.length;
    if (length == null) {
      return 0;
    }
    return _parseLength(length, segments.closing)?.duration ?? 0;
  }

  NoteLength? _parseLength(String lengthText, String? closing) {
    if (closing != "]") {
      _addError("']' is expected.");
    }
    switch (parseLength(lengthText, bpm)) {
      case Ok(value: final length):
        return length;
      case Err(:final error):
        errors.add(error);
        return null;
    }
  }

  SlideTrack? _parseSlideTrack(String text, int headButtonNumber) {
    final parts = _slidePartPattern
        .allMatches(text)
        .map(
          (partMatch) => (
            shape: partMatch.group(1)!,
            endButton: partMatch.group(2)!,
            leadingModifier: partMatch.group(3)!,
            length: partMatch.group(4),
            closing: partMatch.group(5),
            trailingModifier: partMatch.group(6)!,
          ),
        )
        .toList();
    final unread = text.replaceAll(_slidePartPattern, "");
    if (parts.isEmpty || unread.isNotEmpty) {
      _addError("Cannot read SLIDE $text");
      return null;
    }

    if (parts.length >= 2 && parts.any((p) => p.shape == "w")) {
      _addError("w SLIDEs cannot be connected with other shapes.");
      return null;
    }
    final lengthCount = parts.where((p) => p.length != null).length;
    if (lengthCount == 0) {
      _addError("SLIDE must have a length.");
      return null;
    }
    final isOverall = lengthCount == 1 && parts.last.length != null;
    if (!isOverall && lengthCount != parts.length) {
      _addError("Set the SLIDE length to the last part only or to all parts.");
      return null;
    }

    final paths = <List<SlidePart>>[];
    var start = headButtonNumber;
    for (final part in parts) {
      final path = _parseSlidePart(part, start);
      if (path == null) {
        return null;
      }
      paths.add(path);
      start = path.last.end;
    }

    final lengths = <NoteLength>[];
    for (final part in parts) {
      if (part.length case final lengthText?) {
        final length = _parseLength(lengthText, part.closing);
        if (length == null) {
          return null;
        }
        lengths.add(length);
      }
    }
    final wait = lengths.first.wait;
    if (wait == null) {
      _addError("Cannot determine the SLIDE wait. Did you set a BPM?");
      return null;
    }

    for (final (i, part) in parts.indexed) {
      _checkModifiers(
        part.leadingModifier + part.trailingModifier,
        i == parts.length - 1 ? "b" : "",
      );
    }

    final isBreak = _isBreak(parts.last.leadingModifier + parts.last.trailingModifier);
    if (isOverall) {
      return SlideTrackWithOverallDuration(
        wait: wait,
        isBreak: isBreak,
        parts: [for (final path in paths) ...path],
        duration: lengths.single.duration,
      );
    } else {
      return SlideTrackWithSeparatedDurations(
        wait: wait,
        isBreak: isBreak,
        parts: [
          for (final (i, path) in paths.indexed) ..._withDurations(path, lengths[i].duration),
        ],
      );
    }
  }

  List<SlidePart>? _parseSlidePart(_SlidePartMatchSegments part, int start) {
    final end = _parseButton(part.endButton);
    if (end == null) {
      return null;
    }

    final signedDistance = _signedDistance(start, end);
    final distance = signedDistance.abs();

    switch (part.shape) {
      case "-":
        if (distance < 2) {
          _addError("Straight SLIDEs must be at least 2 buttons away.");
          return null;
        }
        return [(shape: .straight, end: end)];
      case ">" when [7, 8, 1, 2].contains(start):
        return [(shape: .clockwise, end: end)];
      case ">" when [3, 4, 5, 6].contains(start):
        return [(shape: .counterclockwise, end: end)];
      case "<" when [7, 8, 1, 2].contains(start):
        return [(shape: .counterclockwise, end: end)];
      case "<" when [3, 4, 5, 6].contains(start):
        return [(shape: .clockwise, end: end)];
      case "^":
        if ([0, 4].contains(distance)) {
          _addError("'^' SLIDEs cannot have the same start and end points, or opposite ones.");
          return null;
        }
        return [(shape: signedDistance > 0 ? .clockwise : .counterclockwise, end: end)];
      case "v":
        if ([0, 4].contains(distance)) {
          _addError("v SLIDEs cannot have the same start and end points, or opposite ones.");
          return null;
        }
        return [(shape: .v, end: end)];
      case "p":
        return [(shape: .p, end: end)];
      case "q":
        return [(shape: .q, end: end)];
      case "pp":
        return [(shape: .pp, end: end)];
      case "qq":
        return [(shape: .qq, end: end)];
      case "s":
        if (distance != 4) {
          _addError("s SLIDEs must have the opposite start and end points.");
          return null;
        }
        return [(shape: .s, end: end)];
      case "z":
        if (distance != 4) {
          _addError("z SLIDEs must have the opposite start and end points.");
          return null;
        }
        return [(shape: .z, end: end)];
      case "w":
        if (distance != 4) {
          _addError("w SLIDEs must have the opposite start and end points.");
          return null;
        }
        return [(shape: .wifi, end: end)];
      case final shape when shape.startsWith("V"):
        final middle = _parseButton(shape[1]);
        if (middle == null) {
          return null;
        }
        if (_signedDistance(start, middle).abs() != 2 ||
            _signedDistance(middle, end).abs() < 2 ||
            start == end) {
          _addError(
            "Invalid V SLIDE. For details, please refer to Simai wiki.",
          );
          return null;
        }
        return [(shape: .straight, end: middle), (shape: .straight, end: end)];
      default:
        _addError("Unrecognized SLIDE shape '${part.shape}'.");
        return null;
    }
  }

  int _signedDistance(int from, int to) {
    final forward = (to - from) % maxButtonNumber;
    return forward > maxButtonNumber / 2 ? forward - maxButtonNumber : forward;
  }

  List<SlidePartWithDuration> _withDurations(List<SlidePart> path, double duration) {
    double lineLength(int distance) => sin(pi * (distance % maxButtonNumber) / maxButtonNumber);

    if (path case [final first, final second]) {
      // The passing point of `V` is always 2 buttons away from the start.
      final firstLength = lineLength(2);
      final secondLength = lineLength(second.end - first.end);
      final firstDuration = duration * firstLength / (firstLength + secondLength);
      return [
        (shape: first.shape, end: first.end, duration: firstDuration),
        (shape: second.shape, end: second.end, duration: duration - firstDuration),
      ];
    }
    return [(shape: path.single.shape, end: path.single.end, duration: duration)];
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
