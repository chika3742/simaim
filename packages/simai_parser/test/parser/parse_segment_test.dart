import "package:simai_parser/simai_parser.dart";
import "package:test/test.dart";

void main() {
  group("parse segment", () {
    Tap tap(int button) => .new(button: button, isBreak: false, isEx: false, shape: .normal);

    // The segment starts at 1 second and its BPM is 120.
    // dart format off
    final cases = <(String caseName, String input, List<(double time, List<Note> notes)> expected, int errorCount)>[
      ("empty segment", "", [], 0),
      ("each notes are in the same group", "1/2", [(1, [tap(1), tap(2)])], 0),
      ("pseudo each groups are shifted by 0.001 seconds", "1`2`3/4", [(1, [tap(1)]), (1.001, [tap(2)]), (1.002, [tap(3), tap(4)])], 0),
      ("BPM of the segment is used for the length", "1h[2:1]", [(1, [Hold(button: 1, duration: 1, isBreak: false, isEx: false)])], 0),
      ("empty pseudo each group is skipped but shifts the time (error)", "1``2", [(1, [tap(1)]), (1.002, [tap(2)])], 1),
      ("valid notes are kept (error)", "1/9", [(1, [tap(1)])], 1),
      ("same errors are reported once (error)", "9/9", [], 1),
      ("both split errors and note errors are reported (error)", "12/9", [(1, [tap(1), tap(2)])], 2),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        final result = parseSegment(
          .new(time: 1, bpm: 120, hSpeedFactor: 1, range: .new(start: 3, end: 9), notes: c.$2),
        );
        expect(result.groups.map((g) => g.time), [for (final e in c.$3) closeTo(e.$1, 1e-9)]);
        expect(result.groups.map((g) => g.notes), c.$3.map((e) => e.$2));
        expect(
          result.errors.map((e) => (e.range.start, e.range.end)),
          List.filled(c.$4, (3, 9)),
          reason: "Messages: ${result.errors.map((e) => e.error.message)}",
        );
      });
    }
  });
}
