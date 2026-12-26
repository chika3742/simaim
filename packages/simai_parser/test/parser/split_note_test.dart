import "package:simai_parser/src/parser/split_note.dart";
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
        final result = splitNote(
          .new(time: 0, bpm: 0, hSpeedFactor: 0, range: .new(start: 0, end: 0), notes: c.$2),
        );
        expect(result.groups, c.$3);
        expect(result.errors.length, c.$4);
      });
    }
  });
}
