import "package:simai_parser/simai_parser.dart";
import "package:test/test.dart";

void main() {
  group("parse note", () {
    // dart format off
    const cases = <(String caseName, String input, Note? expected, int errorCount)>[
      ("tap with EX and break", "3xb", Tap(button: 3, isBreak: true, isEx: true, shape: .normal), 0),
      ("rotating star tap", r"1$$", Tap(button: 1, isBreak: false, isEx: false, shape: .rotatingStar), 0),
      ("hold with break and EX", "7bxh[2:1]", Hold(button: 7, duration: 1, isBreak: true, isEx: true), 0),
      ("hold without length", "3h", Hold(button: 3, duration: 0, isBreak: false, isEx: false), 0),
      ("touch C2 is the same as C", "C2", Touch(sensor: (area: .c, number: 1), isFirework: false), 0),
      ("touch with firework", "B7f", Touch(sensor: (area: .b, number: 7), isFirework: true), 0),
      ("touch C without number", "C", Touch(sensor: (area: .c, number: 1), isFirework: false), 0),
      ("touch C with firework", "Cf", Touch(sensor: (area: .c, number: 1), isFirework: true), 0),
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
