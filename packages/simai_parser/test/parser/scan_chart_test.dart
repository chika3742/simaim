import "package:simai_parser/simai_parser.dart";
import "package:test/test.dart";

typedef ScanCase = (
  String name,
  String text, {
  List<(double, String)> segments, // time, notes
  List<(int, int)> errors, // start, end
});

void main() {
  const successCases = <ScanCase>[
    (
      "empty segments advance the time",
      "(120){4}1,,3,,E",
      segments: [(0, "1"), (0.5, ""), (1, "3"), (1.5, "")],
      errors: [],
    ),
    (
      "divisor change applies from the next interval",
      "(120){4}1,{8}2,3,",
      segments: [(0, "1"), (0.5, "2"), (0.75, "3")],
      errors: [],
    ),
    (
      "BPM change applies from the next interval",
      "(120){4}1,(60)2,3,",
      segments: [(0, "1"), (0.5, "2"), (1.5, "3")],
      errors: [],
    ),
    ("initial divisor is 4", "(120)1,2,", segments: [(0, "1"), (0.5, "2")], errors: []),
    (
      "integer or decimal part of a number can be omitted",
      "(120.){.5}1,2,",
      segments: [(0, "1"), (4, "2")],
      errors: [],
    ),
    (
      "fixed interval works without a BPM",
      "{#0.25}1,2,",
      segments: [(0, "1"), (0.25, "2")],
      errors: [],
    ),
    (
      "BPM change is ignored while the fixed interval is lasting",
      "(120){#0.25}1,(60)2,3,",
      segments: [(0, "1"), (0.25, "2"), (0.5, "3")],
      errors: [],
    ),
    (
      "fixed interval ends when a divisor is set",
      "(120){#0.25}1,{4}2,3,",
      segments: [(0, "1"), (0.25, "2"), (0.75, "3")],
      errors: [],
    ),
    ("empty input has no segments", "", segments: [], errors: []),
    ("whitespaces in notes are ignored", "(120){4}1 /\t\r\n5,", segments: [(0, "1/5")], errors: []),
    (
      "slides are not recognized as HS markers",
      "(120){4}1<5[8:1],2>6[8:1],",
      segments: [(0, "1<5[8:1]"), (0.5, "2>6[8:1]")],
      errors: [],
    ),
    (
      "E touch notes are not recognized as the end mark",
      "(120){4}E1,E",
      segments: [(0, "E1")],
      errors: [],
    ),
    ("text after E is not read", "(120){4}1,E 3,", segments: [(0, "1")], errors: []),
    (
      "invalid notes are not reported by the scanner",
      "(120){4}1|2,",
      segments: [(0, "1|2")],
      errors: [],
    ),
    (
      "HS markers are not included in notes",
      "(120){4}1,<HS*2>2,<HS*-1.5>3,<HS*0>4,",
      segments: [(0, "1"), (0.5, "2"), (1, "3"), (1.5, "4")],
      errors: [],
    ),
    (
      "commas in comments are not counted",
      "(120){4}1, || 2,3,\n4,",
      segments: [(0, "1"), (0.5, "4")],
      errors: [],
    ),
    (
      "notes can continue after a comment",
      "(120){4}1/ || memo\n5,",
      segments: [(0, "1/5")],
      errors: [],
    ),
    ("comment can end without a newline", "(120){4}1, || memo", segments: [(0, "1")], errors: []),
    (
      "beat directive before the first segment",
      "||@beat=3/4\n(120){4}1,",
      segments: [(0, "1")],
      errors: [],
    ),
    (
      "beat directive ending with CRLF",
      "(120){4}1, ||@beat=6/8\r\n2,",
      segments: [(0, "1"), (0.5, "2")],
      errors: [],
    ),
    (
      "beat directive at the end of the text",
      "(120){4}1, ||@beat=3/4",
      segments: [(0, "1")],
      errors: [],
    ),
    (
      "beat directive can contain spaces around the slash",
      "||@beat=3 / 4\n(120){4}1,",
      segments: [(0, "1")],
      errors: [],
    ),
  ];

  final errorCases = <ScanCase>[
    // no closing tokens (using values can read)
    ("unclosed BPM followed by a divisor", "(120{4}1,", segments: [(0, "1")], errors: [(0, 4)]),
    (
      "unclosed BPM does not extend to a later closing parenthesis",
      "(120{4}1,(60)2,3,",
      segments: [(0, "1"), (0.5, "2"), (1.5, "3")],
      errors: [(0, 4)],
    ),
    ("unclosed BPM at the end of the text", "(120", segments: [], errors: [(0, 4)]),
    (
      "unclosed divisor",
      "(120){4}1,{8 2,3,",
      segments: [(0, "1"), (0.5, "2"), (0.75, "3")],
      errors: [(10, 12)],
    ),

    // invalid values (using the last valid value)
    (
      "zero BPM",
      "(120){4}1,(0)2,3,",
      segments: [(0, "1"), (0.5, "2"), (1, "3")],
      errors: [(10, 12)],
    ),
    (
      "BPM with multiple decimal points",
      "(120){4}1,(3.7.3)2,3,",
      segments: [(0, "1"), (0.5, "2"), (1, "3")],
      errors: [(10, 16)],
    ),
    (
      "empty BPM",
      "(120){4}1,()2,3,",
      segments: [(0, "1"), (0.5, "2"), (1, "3")],
      errors: [(10, 11)],
    ),
    (
      "zero divisor",
      "(120){4}1,{0}2,3,",
      segments: [(0, "1"), (0.5, "2"), (1, "3")],
      errors: [(10, 12)],
    ),
    (
      "zero fixed interval",
      "(120){4}1,{#0}2,3,",
      segments: [(0, "1"), (0.5, "2"), (1, "3")],
      errors: [(10, 13)],
    ),
    ("empty HS", "(120){4}<HS*>1,", segments: [(0, "1")], errors: [(8, 12)]),
    (
      "HS with a minus sign in the middle",
      "(120){4}<HS*1-2>1,",
      segments: [(0, "1")],
      errors: [(8, 15)],
    ),

    (
      "no comma before a divisor",
      "(120){4}1{8}2,3,",
      segments: [(0, "12"), (0.25, "3")],
      errors: [(8, 9)],
    ),
    ("no comma at the end of the chart", "(120){4}1,2", segments: [(0, "1")], errors: [(10, 11)]),
    ("no comma before the end mark", "(120){4}1,2E", segments: [(0, "1")], errors: [(10, 11)]),
    (
      "no comma before a newline and the end mark",
      "(120){4}1,2\nE",
      segments: [(0, "1")],
      errors: [(10, 11)],
    ),
    (
      "no comma before a trailing comment",
      "(120){4}1,2 || memo",
      segments: [(0, "1")],
      errors: [(10, 11)],
    ),
    (
      "missing comma is reported once before consecutive commands",
      "(120){4}1(60){8}2,3,",
      segments: [(0, "12"), (0.5, "3")],
      errors: [(8, 9)],
    ),
    (
      "no BPM is set at the first comma",
      "1,2,(120)3,4,",
      segments: [(0, "1"), (0, "2"), (0, "3"), (0.5, "4")],
      errors: [(1, 2)],
    ),

    (
      "beat denominator is missing",
      "(120){4}1, ||@beat=3/\n2,",
      segments: [(0, "1"), (0.5, "2")],
      errors: [(11, 21)],
    ),
    ("equal mark is missing", "||@beat 3/4\n(120){4}1,", segments: [(0, "1")], errors: [(0, 11)]),
    ("zero beat numerator", "||@beat=0/4\n(120){4}1,", segments: [(0, "1")], errors: [(0, 11)]),
  ];

  final groups = [
    ("scanned successfully when", successCases),
    ("contains errors when", errorCases),
  ];

  for (final entry in groups) {
    group(entry.$1, () {
      for (final c in entry.$2) {
        test(c.$1, () {
          final result = scanChart(c.$2, 0);
          expect(
            result.segments.map((s) => (s.time, s.notes)),
            equals(c.segments),
            reason: "Segments mismatch",
          );
          expect(
            result.errors.map((e) => (e.range.start, e.range.end)),
            equals(c.errors),
            reason: "Messages: ${result.errors.map((e) => e.error.message)}",
          );
        });
      }
    });
  }

  test("No error is thrown even when scanning sequentially", () {
    for (final c in successCases) {
      final text = c.$2;
      for (var i = 0; i < text.length; i++) {
        expect(() => scanChart(text.substring(0, i), 0), returnsNormally);
      }
    }
  });

  void expectSegments<T>(
    String text,
    T Function(Segment s) map,
    List<T> expected, {
    double first = 0.0,
  }) {
    final result = scanChart(text, first);
    expect(result.segments.map(map), expected);
  }

  test("first is added to the time", () {
    expectSegments("(120){4}1,2,", (s) => s.time, [2.5, 3.0], first: 2.5);
  });

  test("BPM is null when unset and BPM changes are recorded", () {
    expectSegments("{#0.25}1,(60)2,3,", (s) => s.bpm, [null, 60, 60]);
  });

  test("HS values are recorded", () {
    expectSegments("(120){4}1,<HS*2>2,<HS*-1.5>3,<HS*0>4,", (s) => s.hSpeedFactor, [1, 2, -1.5, 0]);
  });

  test("last value is used when invalid HS is set", () {
    expectSegments("(120){4}<HS*2>1,<HS*>2,<HS*1-2>3,", (s) => s.hSpeedFactor, [2, 2, 2]);
  });

  test("comma is only the range of empty segments", () {
    expectSegments("(120){4}1,,3,,E", (s) => (s.range.start, s.range.end), [
      (8, 10),
      (10, 11),
      (11, 13),
      (13, 14),
    ]);
  });

  test("not include line breaks and directives to the range", () {
    expectSegments("(120){4}1,\n(60)2,", (s) => (s.range.start, s.range.end), [(8, 10), (15, 17)]);
  });

  test("time signature changes are recorded sequentially", () {
    final result = scanChart("||@beat=3/4\n(120){4}1, ||@beat=6/8\r\n2,", 0);
    expect(
      result.timeSignatures.map(
        (t) => (
          t.segmentIndex,
          (t.signature.numerator, t.signature.denominator),
          (t.directiveRange.start, t.directiveRange.end),
        ),
      ),
      [(0, (3, 4), (0, 11)), (1, (6, 8), (23, 34))],
    );
  });
}
