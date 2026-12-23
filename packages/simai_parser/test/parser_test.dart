import "package:simai_parser/simai_parser.dart";
import "package:simai_parser/src/result.dart";
import "package:test/test.dart";

void main() {
  group("split notes", () {
    // dart format off
    const cases = <(String caseName, String input, List<List<String>> expected, int errorCount)>[
      ("empty group", "", [], 0),
      ("single button", "1", [["1"]], 0),
      ("each button without slash", "12", [["1", "2"]], 0),
      ("each with hold", "1/8h[2:1]", [["1", "8h[2:1]"]], 0),
      ("pseudo each and yellow each", "1`2`3/4", [["1"], ["2"], ["3", "4"]], 0),
      ("pseudo each and touch", "45`Cf", [["4", "5"], ["Cf"]], 0),
      ("2 slides from 1 tap (not processed here)", "8b-3[8:1]*-5[8:1]", [["8b-3[8:1]*-5[8:1]"]], 0),
      ("without and with slash (error)", "12/3", [["1", "2", "3"]], 1),
      ("omitted slash and hold (error)", "12/8h[2:1]", [["1", "2", "8h[2:1]"]], 1),
      ("empty each element (error)", "1//2/", [["1", "2"]], 1),
      ("empty pseudo each element (error)", "1``2`", [["1"], [], ["2"], []], 1),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        final result = splitNotes(
          .new(time: 0, bpm: 0, hSpeedFactor: 0, range: .new(start: 0, end: 0), notes: c.$2),
        );
        expect(result.groups, c.$3);
        expect(result.errors.length, c.$4);
      });
    }
  });

  group("parse length", () {
    // `expected` is null when an error should be returned.
    // dart format off
    const cases = <(String caseName, String input, double? bpm, NoteLength? expected)>[
      ("ratio", "8:3", 120, (wait: 0.5, duration: 0.75)),
      ("ratio with decimal count", "8:1.5", 120, (wait: 0.5, duration: 0.375)),
      ("seconds", "#5.678", 120, (wait: 0.5, duration: 5.678)),
      ("seconds when BPM is unset", "#5.678", null, (wait: null, duration: 5.678)),
      ("written BPM and ratio", "160#8:3", 120, (wait: 0.375, duration: 0.5625)),
      ("written BPM and ratio when BPM is unset", "160#8:3", null, (wait: 0.375, duration: 0.5625)),
      ("written BPM and seconds", "160#2", 120, (wait: 0.375, duration: 2)),
      ("wait and seconds when BPM is unset", "3##1.5", null, (wait: 3, duration: 1.5)),
      ("wait and ratio", "3##8:3", 120, (wait: 3, duration: 0.75)),
      ("wait, written BPM and ratio", "3##160#8:3", 120, (wait: 3, duration: 0.5625)),
      ("zero wait and zero count", "0##8:0", 120, (wait: 0, duration: 0)),
      ("empty (error)", "", 120, null),
      ("integer without # (error)", "2", 120, null),
      ("decimal without # (error)", "1.5", 120, null),
      ("missing count (error)", "8:", 120, null),
      ("too many numbers in ratio (error)", "8:3:1", 120, null),
      ("not a number between valid numbers (error)", "8:x:3", 120, null),
      ("empty BPM and ratio (error)", "#8:3", 120, null),
      ("zero divisor (error)", "0:1", 120, null),
      ("zero BPM (error)", "0#8:3", 120, null),
      ("negative divisor (error)", "-1:2", 120, null),
      ("NaN seconds (error)", "#NaN", 120, null),
      ("empty wait (error)", "##1.5", 120, null),
      ("wait, written BPM and seconds (error)", "3##160#2", 120, null),
      ("ratio when BPM is unset (error)", "8:3", null, null),
      ("wait and ratio when BPM is unset (error)", "3##8:3", null, null),
      ("wait, zero BPM and ratio (error)", "3##0#8:3", 120, null),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        final length = switch (parseLength(c.$2, c.$3)) {
          Ok(:final value) => value,
          Err() => null,
        };
        expect(length, c.$4);
      });
    }
  });
}
