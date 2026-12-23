import "../models/errors.dart";
import "../models/segment.dart";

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
