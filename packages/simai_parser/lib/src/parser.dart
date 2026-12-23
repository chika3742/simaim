import "constants.dart";
import "notes.dart";
import "result.dart";
import "scanner.dart";

class ChartParseError {
  final String message;

  const new({required this.message});

  @override
  String toString() {
    return "ChartParseError: $message";
  }

  @override
  bool operator ==(Object other) => other is ChartParseError && message == other.message;

  @override
  int get hashCode => message.hashCode;
}

/// Outer list: pseudo-EACH groups split by "`". Inner list: notes of the same timing.
typedef NoteSplitResult = ({List<List<String>> groups, List<ChartParseError> errors});

final _buttonPair = RegExp(r"^\d{2}$");

NoteSplitResult splitNotes(Segment segment) {
  if (segment.notes.isEmpty) {
    return (groups: [], errors: []);
  }

  final groups = <List<String>>[];
  final errors = <ChartParseError>{};
  final pseudoGroups = segment.notes.split("`");
  for (final group in pseudoGroups) {
    final elements = group.split("/");

    if (elements.length >= 2 && elements.any(_buttonPair.hasMatch)) {
      errors.add(const .new(message: "Put '/' between all notes."));
    }
    if (elements.any((e) => e.isEmpty)) {
      errors.add(const .new(message: "A note is missing before or after '/' or '`'."));
    }

    groups.add([
      for (final e in elements)
        if (_buttonPair.hasMatch(e)) ...e.split("") else if (e.isNotEmpty) e,
    ]);
  }

  return (groups: groups, errors: errors.toList());
}

/// [wait] is null when it is not written and the BPM is unset.
typedef NoteLength = ({double? wait, double duration});

Result<NoteLength, ChartParseError> parseLength(String content, double? bpm) {
  Result<double?, ChartParseError> beatInterval(double? bpm) {
    if (bpm == null) {
      return .ok(null);
    }
    if (bpm == 0) {
      return .err(const .new(message: "BPM must not be zero."));
    }

    return .ok(secondsPerMinute / bpm);
  }

  Result<double, ChartParseError> ratioToDuration(String ratio, double? bpm) {
    if (bpm == null) {
      return .err(const .new(message: "Set a BPM before this statement."));
    }

    final parts = ratio.split(":");
    if (parts.length != 2) {
      return .err(const .new(message: "Note duration ratio must be a format like '8:3'."));
    }
    final validated = parts
        .map(double.tryParse)
        .nonNulls
        .where((n) => n.isFinite && !n.isNegative)
        .toList();
    if (validated.length != 2) {
      return .err(const .new(message: "Each side of length ratio must be a positive number."));
    }
    final [divisionsPerBar, count] = validated;
    if (divisionsPerBar == 0) {
      return .err(const .new(message: "The left-hand side of ':' must not be zero."));
    }
    if (bpm == 0) {
      return .err(const .new(message: "BPM must not be zero."));
    }

    return .ok(secondsPerMinute / bpm * beatUnit / divisionsPerBar * count);
  }

  Result<double, ChartParseError> tryParseDouble(String input, String label) {
    final n = double.tryParse(input);
    if (n == null || !n.isFinite || n.isNegative) {
      return .err(.new(message: "Invalid value for $label."));
    }
    return .ok(n);
  }

  // parses ratio (like 8:3) or duration (like 1.5)
  Result<double, ChartParseError> lengthToDuration(String length, double? bpm) {
    if (length.contains(":")) {
      return ratioToDuration(length, bpm);
    } else {
      return tryParseDouble(length, "length");
    }
  }

  final Result<(double?, double), ChartParseError> result = switch (content.split("#")) {
    // e.g. 8:3
    [final ratio] => beatInterval(bpm).zip(ratioToDuration(ratio, bpm)),
    // e.g. #1.234
    ["", final seconds] => beatInterval(bpm).zip(tryParseDouble(seconds, "seconds")),
    // e.g. 160#8:3 or 160#2.5
    [final bpm, final length] => tryParseDouble(
      bpm,
      "BPM",
    ).flatMap((bpm) => beatInterval(bpm).zip(lengthToDuration(length, bpm))),
    // e.g. 1.5##2.5 or 1.5##8:3
    [final waitText, "", final length] => tryParseDouble(
      waitText,
      "wait",
    ).zip(lengthToDuration(length, bpm)),
    // e.g. 1.5##160#8:3
    [final waitText, "", final bpm, final ratio] => tryParseDouble(
      waitText,
      "wait",
    ).zip(tryParseDouble(bpm, "BPM").flatMap((bpm) => ratioToDuration(ratio, bpm))),
    _ => .err(const .new(message: "Unrecognized length format.")),
  };

  return result.map((value) => (wait: value.$1, duration: value.$2));
}

typedef NoteParseResult = ({Note? note, List<ChartParseError> errors});

final _notePattern = RegExp(r"^([A-E]?)(\d?)([^\[]*)(?:\[([^\]]*)(\]?))?(.*)$");
final _starPattern = RegExp(r"\$+");

NoteParseResult parseNote(String text, double? bpm) {
  final match = _notePattern.firstMatch(text);
  if (match == null) {
    return (note: null, errors: []);
  }
  final touchArea = match.group(1)!;
  final button = match.group(2)!;
  final modifiers = match.group(3)!;
  final length = match.group(4);
  final closing = match.group(5);
  final trailingModifiers = match.group(6)!;

  final isTouch = touchArea.isNotEmpty;
  final isHold = modifiers.contains("h");
  final isBreak = modifiers.contains("b");
  final isEx = modifiers.contains("x");
  final isFirework = modifiers.contains("f");

  Result<int, ChartParseError> tryParseButton({bool require = true, int max = maxButtonNumber}) {
    if (button.isEmpty) {
      if (require) {
        return .err(const .new(message: "Please specify a button number."));
      } else {
        return .ok(1);
      }
    }
    final parsed = int.tryParse(button);
    if (parsed == null) {
      return .err(const .new(message: "Must be a valid button number."));
    }
    if (parsed < minButtonNumber || parsed > max) {
      return .err(.new(message: "Button number '$parsed' is not valid."));
    }
    return .ok(parsed);
  }

  Result<Sensor, ChartParseError> tryParseSensor() {
    final SensorArea? sensorArea = switch (touchArea) {
      "A" => .a,
      "B" => .b,
      "C" => .c,
      "D" => .d,
      "E" => .e,
      _ => null,
    };
    if (sensorArea == null) {
      return .err(.new(message: "Invalid TOUCH sensor area."));
    }

    return switch (tryParseButton(
      require: sensorArea != .c,
      max: sensorArea == .c ? maxCTouchSensorNumber : maxButtonNumber,
    )) {
      Ok(value: final number) => .ok((area: sensorArea, number: sensorArea == .c ? 1 : number)),
      Err(:final error) => .err(error),
    };
  }

  Note? note;
  final errors = <ChartParseError>{};

  double parseDuration() {
    if (length == null) {
      return 0;
    }
    if (closing != "]") {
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

  void checkModifiers(String modifiers, String allowed) {
    var rest = modifiers;
    for (final c in allowed.split("")) {
      rest = rest.replaceFirst(c, "");
    }
    if (rest.isNotEmpty) {
      errors.add(.new(message: "Unexpected modifier '$rest'."));
    }
  }

  checkModifiers(trailingModifiers, "");

  switch ((isTouch, isHold)) {
    case (false, false): // TAP
      final TapShape? shape = switch (_starPattern
          .allMatches(modifiers)
          .map((m) => m[0])
          .toList()) {
        [] => .normal,
        [r"$"] => .star,
        [r"$$"] => .rotatingStar,
        _ => null,
      };
      if (shape == null) {
        errors.add(.new(message: "Invalid star shape decoration for the TAP."));
      }
      checkModifiers(modifiers.replaceAll(_starPattern, ""), "bx");
      switch (tryParseButton()) {
        case Ok(value: final button):
          note = Tap(button: button, isBreak: isBreak, isEx: isEx, shape: shape ?? .normal);
        case Err(:final error):
          errors.add(error);
      }
      if (length != null) {
        errors.add(.new(message: "TAP cannot have a length."));
      }

    case (true, false): // TOUCH
      checkModifiers(modifiers, "f");
      switch (tryParseSensor()) {
        case Ok(value: final sensor):
          note = Touch(sensor: sensor, isFirework: isFirework);
        case Err(:final error):
          errors.add(error);
      }
      if (length != null) {
        errors.add(
          .new(
            message:
                "TOUCH cannot have a length. If you want to make this TOUCH HOLD, add a 'h' before '$length'.",
          ),
        );
      }

    case (false, true): // HOLD
      checkModifiers(modifiers, "hbx");
      switch (tryParseButton()) {
        case Ok(value: final button):
          note = Hold(button: button, duration: parseDuration(), isBreak: isBreak, isEx: isEx);
        case Err(:final error):
          errors.add(error);
      }

    case (true, true): // TOUCH HOLD
      checkModifiers(modifiers, "hf");
      switch (tryParseSensor()) {
        case Ok(value: final sensor):
          note = TouchHold(sensor: sensor, duration: parseDuration(), isFirework: isFirework);
        case Err(:final error):
          errors.add(error);
      }
  }

  return (note: note, errors: errors.toList());
}
