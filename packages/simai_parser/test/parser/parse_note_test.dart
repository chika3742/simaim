import "package:simai_parser/simai_parser.dart";
import "package:simai_parser/src/parser/parse_note.dart";
import "package:test/test.dart";

void main() {
  group("parse note", () {
    // dart format off
    final cases = <(String caseName, String input, Note? expected, int errorCount)>[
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

      // slides
      (
        "straight slide",
        r"8-2[8:3]",
        Slide(
          button: 8, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 2),
              ],
            ),
          ],
        ),
        0,
      ),
      for (final (shape, end) in <(SlideShape shape, int end)>[
        (.p, 2), (.q, 2), (.pp, 2), (.qq, 2), (.v, 2), (.s, 4), (.z, 4),
      ])
        (
          "${shape.name} slide",
          "8${shape.name}$end[8:3]",
          Slide(
            button: 8, isBreak: false, isEx: false, head: .star,
            tracks: [
              SlideTrackWithOverallDuration(
                wait: 0.5, isBreak: false, duration: 0.75,
                parts: [
                  (shape: shape, end: end),
                ],
              ),
            ],
          ),
          0,
        ),
      (
        "w slide",
        "8w4[8:3]",
        Slide(
          button: 8, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .wifi, end: 4),
              ],
            ),
          ],
        ),
        0,
      ),
      for (final slide in <String>["2>4", "6<4", "1>1", "8^2"])
        (
          "$slide slide (clockwise)",
          "$slide[8:3]",
          Slide(
            button: int.parse(slide[0]), isBreak: false, isEx: false, head: .star,
            tracks: [
              SlideTrackWithOverallDuration(
                wait: 0.5, isBreak: false, duration: 0.75,
                parts: [
                  (shape: .clockwise, end: int.parse(slide[2])),
                ],
              ),
            ],
          ),
          0,
        ),
      for (final slide in <String>["3>5", "7<5", "1^7", "6^3"])
        (
          "$slide slide (counterclockwise)",
          "$slide[8:3]",
          Slide(
            button: int.parse(slide[0]), isBreak: false, isEx: false, head: .star,
            tracks: [
              SlideTrackWithOverallDuration(
                wait: 0.5, isBreak: false, duration: 0.75,
                parts: [
                  (shape: .counterclockwise, end: int.parse(slide[2])),
                ],
              ),
            ],
          ),
          0,
        ),
      for (final slide in <String>["1-2", "8-1", "1^1", "1^5", "1v1", "1v5", "1s4", "1z4", "1w4", "1V48", "1V34", "1V31", "1V95", "1V3", "1w5-3"])
        (
          "Invalid slide ($slide)",
          "$slide[8:3]",
          Slide(
            button: int.parse(slide[0]), isBreak: false, isEx: false, head: .star,
            tracks: [],
          ),
          1,
        ),
      for (final slide in <String>["1V35", "1V75"])
        (
          "Large V slide ($slide)",
          "$slide[8:3]",
          Slide(
            button: int.parse(slide[0]), isBreak: false, isEx: false, head: .star,
            tracks: [
              SlideTrackWithOverallDuration(
                wait: 0.5, isBreak: false, duration: 0.75,
                parts: [
                  (shape: .straight, end: int.parse(slide[2])),
                  (shape: .straight, end: int.parse(slide[3])),
                ],
              ),
            ],
          ),
          0,
        ),
      (
        "V slide with separated durations",
        "1V35[2:1]-1[2:1]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithSeparatedDurations(
              wait: 0.5, isBreak: false,
              parts: [
                (shape: .straight, end: 3, duration: 0.5),
                (shape: .straight, end: 5, duration: 0.5),
                (shape: .straight, end: 1, duration: 1),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "concatenated slide",
        "1-4q7-2[1:2]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 4,
              parts: [
                (shape: .straight, end: 4),
                (shape: .q, end: 7),
                (shape: .straight, end: 2),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "concatenated slide with circumference shape",
        "1-4>6[8:3]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
                (shape: .counterclockwise, end: 6),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "concatenated slide with separated durations",
        "1-4[2:1]q7[2:1]-2[1:1]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithSeparatedDurations(
              wait: 0.5, isBreak: false,
              parts: [
                (shape: .straight, end: 4, duration: 1),
                (shape: .q, end: 7, duration: 1),
                (shape: .straight, end: 2, duration: 2),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "on separated concat slide, respect only the first wait",
        "1-4[2:1]q7[3##1]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithSeparatedDurations(
              wait: 0.5, isBreak: false,
              parts: [
                (shape: .straight, end: 4, duration: 1),
                (shape: .q, end: 7, duration: 1),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "length specification is insufficient on separated-length slide",
        "1-4[2:1]q7-2[1:1]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [],
        ),
        1,
      ),
      (
        "invalid second slide on concat slide",
        "1-4-5[8:3]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [],
        ),
        1,
      ),
      (
        "2 tracks from 1 button (head note is a BREAK)",
        "8b-3[8:1]*-5[8:1]",
        Slide(
          button: 8, isBreak: true, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.25,
              parts: [
                (shape: .straight, end: 3),
              ],
            ),
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.25,
              parts: [
                (shape: .straight, end: 5),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "second track is invalid and the first track is preserved",
        "1-4[8:3]*-9[8:3]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
              ],
            ),
          ],
        ),
        1,
      ),
      (
        "second track is missing after '*'",
        "1-4[8:3]*",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
              ],
            ),
          ],
        ),
        1,
      ),
      (
        "EX head note on SLIDE",
        "1x-4[8:3]",
        Slide(
          button: 1, isBreak: false, isEx: true, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "normal-look TAP head note on SLIDE and EX BREAK",
        "1@bx-5[8:1]",
        Slide(
          button: 1, isBreak: true, isEx: true, head: .tap,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.25,
              parts: [
                (shape: .straight, end: 5),
              ],
            ),
          ],
        ),
        0,
      ),
      for (final (symbol, head) in <(String symbol, SlideHead head)>[("?", .fadeInOnly), ("!", .hidden)])
        (
          "${head.name} head note on SLIDE",
          "1$symbol-5[2:1]",
          Slide(
            button: 1, isBreak: false, isEx: false, head: head,
            tracks: [
              SlideTrackWithOverallDuration(
                wait: 0.5, isBreak: false, duration: 1,
                parts: [
                  (shape: .straight, end: 5),
                ],
              ),
            ],
          ),
          0,
        ),
      (
        "BREAK after length applies only to the track",
        "1-4[8:3]b",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: true, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "BREAK before length applies only to the track",
        "4-2-8b[8:1]",
        Slide(
          button: 4, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: true, duration: 0.25,
              parts: [
                (shape: .straight, end: 2),
                (shape: .straight, end: 8),
              ],
            ),
          ],
        ),
        0,
      ),
      (
        "multiple head types on SLIDE (error)",
        "1?!-5[2:1]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 1,
              parts: [
                (shape: .straight, end: 5),
              ],
            ),
          ],
        ),
        1,
      ),
      (
        "unknown head modifier on SLIDE (error)",
        "1h-4[8:3]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
              ],
            ),
          ],
        ),
        1,
      ),
      (
        "BREAK in the middle of concat slide is ignored (error)",
        "1-4b-7[8:3]",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: false, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
                (shape: .straight, end: 7),
              ],
            ),
          ],
        ),
        1,
      ),
      (
        "duplicated BREAK on track (error)",
        "1-4b[8:3]b",
        Slide(
          button: 1, isBreak: false, isEx: false, head: .star,
          tracks: [
            SlideTrackWithOverallDuration(
              wait: 0.5, isBreak: true, duration: 0.75,
              parts: [
                (shape: .straight, end: 4),
              ],
            ),
          ],
        ),
        1,
      ),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        final result = parseNote(c.$2, 120);
        expect(result.note, c.$3);
        expect(result.errors.length, c.$4);
      });
    }

    test("Concatenated and separated durations Large V slide", () {
      final slide = parseNote("1V37[2:1]-1[2:1]", 120).note! as Slide;
      final track = slide.tracks.single as SlideTrackWithSeparatedDurations;
      expect(
        track.parts.map((p) => p.duration),
        [closeTo(0.414, 0.001), closeTo(0.586, 0.001), 1],
      );
    });
  });
}
