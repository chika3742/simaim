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

  group("parse note", () {
    // dart format off
    const cases = <(String caseName, String input, Note? expected, int errorCount)>[
      ("tap with EX and break", "3xb", Tap(button: 3, isBreak: true, isEx: true, shape: .normal), 0),
      ("rotating star tap", r"1$$", Tap(button: 1, isBreak: false, isEx: false, shape: .rotatingStar), 0),
      ("hold with break and EX", "7bxh[2:1]", Hold(button: 7, duration: 1, isBreak: true, isEx: true), 0),
      ("hold without length", "3h", Hold(button: 3, duration: 0, isBreak: false, isEx: false), 0),
      ("touch C2 is the same as C", "C2", Touch(sensor: (area: .c, number: 1), isFirework: false), 0),
      ("touch with firework", "B7f", Touch(sensor: (area: .b, number: 7), isFirework: true), 0),
      ("touch hold with firework", "Chf[1:2]", TouchHold(sensor: (area: .c, number: 1), duration: 4, isFirework: true), 0),
      ("firework on tap (error)", "1f", Tap(button: 1, isBreak: false, isEx: false, shape: .normal), 1),
      ("length on tap (error)", "1[8:3]", Tap(button: 1, isBreak: false, isEx: false, shape: .normal), 1),
      ("three buttons without slash (error)", "123", Tap(button: 1, isBreak: false, isEx: false, shape: .normal), 1),
      ("hold with invalid length (error)", "1h[8:x]", Hold(button: 1, duration: 0, isBreak: false, isEx: false), 1),
      ("hold with unclosed length (error)", "1h[8:3", Hold(button: 1, duration: 0.75, isBreak: false, isEx: false), 1),
      ("invalid button (error)", "9", null, 1),
      ("invalid sensor number (error)", "A9", null, 1),
      ("invalid sensor number of C (error)", "C3", null, 1),
      ("no button (error)", "b", null, 1),
      ("unknown modifier (error)", "2a", Tap(button: 2, isBreak: false, isEx: false, shape: .normal), 1),
      ("duplicated modifier (error)", "1bb", Tap(button: 1, isBreak: true, isEx: false, shape: .normal), 1),
      ("touch hold without length", "Ch", TouchHold(sensor: (area: .c, number: 1), duration: 0, isFirework: false), 0),
      ("touch hold with unclosed length (error)", "Ch[8:3", TouchHold(sensor: (area: .c, number: 1), duration: 0.75, isFirework: false), 1),
      ("length on touch (error)", "B1[8:3]", Touch(sensor: (area: .b, number: 1), isFirework: false), 1),
      ("break after length (error)", "1h[8:3]b", Hold(button: 1, duration: 0.75, isBreak: false, isEx: false), 1),
      ("separated star marks (error)", r"1$b$$", Tap(button: 1, isBreak: true, isEx: false, shape: .normal), 1),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        final result = parseNote(c.$2, 120);
        expect(result.note, c.$3);
        expect(result.errors.length, c.$4);
      });
    }
  });
}
