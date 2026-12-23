import "constants.dart";
import "result.dart";
import "scanner.dart";

class ChartParseError {
  final String message;

  const new({required this.message});

  @override
  String toString() {
    return "ChartParseError: $message";
  }
}

/// Outer list: pseudo-EACH groups split by "`". Inner list: notes of the same timing.
typedef NoteSplitResult = ({List<List<String>> groups, List<ChartParseError> errors});

NoteSplitResult splitNotes(Segment segment) {
  final buttonPair = RegExp(r"^\d{2}$");

  if (segment.notes.isEmpty) {
    return (groups: [], errors: []);
  }

  final groups = <List<String>>[];
  // Const instances are identical, so the same error is reported once per segment
  final errors = <ChartParseError>{};
  final pseudoGroups = segment.notes.split("`");
  for (final group in pseudoGroups) {
    final elements = group.split("/");

    if (elements.length >= 2 && elements.any(buttonPair.hasMatch)) {
      errors.add(const .new(message: "Put '/' between all notes."));
    }
    if (elements.any((e) => e.isEmpty)) {
      errors.add(const .new(message: "A note is missing before or after '/' or '`'."));
    }

    groups.add([
      for (final e in elements)
        if (buttonPair.hasMatch(e)) ...e.split("") else if (e.isNotEmpty) e,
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
