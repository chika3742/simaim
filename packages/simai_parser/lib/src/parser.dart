import "../simai_parser.dart";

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
