import "../constants.dart";
import "../models/errors.dart";
import "../models/notes.dart";
import "../models/segment.dart";
import "parse_note.dart";
import "split_note.dart";

typedef NoteGroup = ({double time, List<Note> notes});
typedef SegmentParseResult = ({List<NoteGroup> groups, List<RangedChartError> errors});

SegmentParseResult parseSegment(Segment segment) {
  final groups = <NoteGroup>[];
  final (groups: pseudoGroup, errors: splitNoteErrors) = splitNote(segment);
  final errors = <ChartError>{...splitNoteErrors};
  for (final (i, eachGroup) in pseudoGroup.indexed) {
    final notes = <Note>[];
    for (final noteText in eachGroup) {
      final noteParseResult = parseNote(noteText, segment.bpm);
      errors.addAll(noteParseResult.errors);
      if (noteParseResult.note case final note?) {
        notes.add(note);
      }
    }
    if (notes.isNotEmpty) {
      groups.add((time: segment.time + pseudoEachShiftSeconds * i, notes: notes));
    }
  }

  return (
    groups: groups,
    errors: errors.map((e) => RangedChartError(range: segment.range, error: e)).toList(),
  );
}
