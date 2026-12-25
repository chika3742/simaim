import "package:simai_parser/simai_parser.dart";
import "package:test/test.dart";

void main() {
  group("read a value", () {
    // dart format off
    final cases = <(String caseName, String text, String? Function(Maidata) read, String? expected)>[
      ("line break at the end is removed", "&title=A\r\n&artist=B", (m) => m.title, "A"),
      ("last entry without a line break", "&title=A\r\n&artist=B", (m) => m.artist, "B"),
      ("text before the first entry is skipped", "memo\n&title=A\n", (m) => m.title, "A"),
      ("equal sign in a value", "&title=a=b\n", (m) => m.title, "a=b"),
      ("ampersand in a value", "&title=Live & Learn &x=1\n&artist=B\n", (m) => m.title, "Live & Learn &x=1"),
      ("empty title", "&title=\n&artist=B\n", (m) => m.title, ""),
      ("missing title", "&artist=B\n", (m) => m.title, null),
      ("last one is used when a key is written twice", "&title=A\n&title=B\n", (m) => m.title, "B"),
      ("clock count", "&clock_count=4\n", (m) => m.clockCount, "4"),
      ("designer for the difficulty", "&des=A\n&des_5=B\n", (m) => m.designerFor(5), "B"),
      ("common designer is used when the difficulty has no designer", "&des=A\n&des_4=B\n", (m) => m.designerFor(5), "A"),
      ("common designer is used when the designer for the difficulty is empty", "&des=A\n&des_5=\n", (m) => m.designerFor(5), "A"),
      ("empty designer", "&des=\n", (m) => m.designerFor(5), null),
      ("level with a plus sign", "&lv_5=13+\n", (m) => m.levelFor(5), "13+"),
      ("empty level", "&lv_5=\n", (m) => m.levelFor(5), null),
      ("level without a difficulty is not used", "&lv=13\n", (m) => m.levelFor(5), null),
      ("notes end before the next entry", "&inote_5=1,\n2,\nE\n&lv_5=13\n", (m) => m.notesFor(5), "1,\n2,\nE"),
      ("only line breaks at the end of notes are removed", "&inote_5=\n(120){4}\n1,\n\n2,\nE\n\n", (m) => m.notesFor(5), "\n(120){4}\n1,\n\n2,\nE"),
      ("notes of another difficulty are not used", "&inote_4=1,\n", (m) => m.notesFor(5), null),
      ("notes without a difficulty are not used", "&inote=1,\n", (m) => m.notesFor(5), null),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        expect(c.$3(.parse(c.$2)), c.$4);
      });
    }
  });

  group("read first of difficulty 5", () {
    // `expected` is null when the value cannot be read as a number.
    // dart format off
    const cases = <(String caseName, String text, double? expected)>[
      ("decimal", "&first=2.53\n", 2.53),
      ("negative", "&first=-0.1\n", -0.1),
      ("missing", "&title=A\n", 0),
      ("empty", "&first=\n", 0),
      ("value for the difficulty", "&first=1.234\n&first_5=3.500\n", 3.5),
      ("value for the difficulty without a common value", "&first_5=2\n", 2),
      ("common value is used when the difficulty has no value", "&first=1.234\n&first_4=3.500\n", 1.234),
      ("common value is used when the value for the difficulty is empty", "&first=1.234\n&first_5=\n", 1.234),
      ("not a number", "&first=abc\n", null),
      ("NaN", "&first=NaN\n", null),
      ("infinity", "&first=Infinity\n", null),
      ("common value is not used when the value for the difficulty is not a number", "&first=1\n&first_5=abc\n", null),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        expect(Maidata.parse(c.$2).firstFor(5), c.$3);
      });
    }
  });

  group("write text", () {
    // dart format off
    final cases = <(String caseName, String text, Maidata Function(Maidata) edit, String expected)>[
      // Without changes
      ("text is the same when nothing is changed", "memo\n&title=A\r\n\r\n&x=1 \n&inote_5=\n1,\n\nE\n&lv_5=13", (m) => m, "memo\n&title=A\r\n\r\n&x=1 \n&inote_5=\n1,\n\nE\n&lv_5=13"),
      ("text without entries is the same", "memo", (m) => m, "memo"),
      ("both entries are kept when a key is written twice", "&inote_5=1,\n&inote_5=2,\n", (m) => m, "&inote_5=1,\n&inote_5=2,\n"),

      // Replace
      ("replaced entry keeps its position", "&inote_5=1,\n&lv_5=13\n", (m) => m.withNotes(5, "2,"), "&inote_5=2,\n&lv_5=13\n"),
      ("replaced entry keeps CRLF and empty lines", "&title=A\r\n\r\n&lv_5=13\r\n", (m) => m.withTitle("B"), "&title=B\r\n\r\n&lv_5=13\r\n"),
      ("empty value is replaced", "&title=\n&artist=B\n", (m) => m.withTitle("A"), "&title=A\n&artist=B\n"),
      ("line breaks at the end of the new notes are not added", "&inote_5=1,\nE\n", (m) => m.withNotes(5, "1,\nE\n\n"), "&inote_5=1,\nE\n"),
      ("only the last one is replaced when a key is written twice", "&inote_5=1,\n&inote_5=2,\n", (m) => m.withNotes(5, "3,"), "&inote_5=1,\n&inote_5=3,\n"),
      ("common designer is replaced", "&des=A\n&des_5=B\n", (m) => m.withDesigner("C"), "&des=C\n&des_5=B\n"),
      ("designer for the difficulty is replaced", "&des=A\n&des_5=B\n", (m) => m.withDesigner("C", difficulty: 5), "&des=A\n&des_5=C\n"),

      // Remove
      ("first for the difficulty is removed", "&first=1\n&first_5=2\n&lv_5=13\n", (m) => m.withoutFirstFor(5), "&first=1\n&lv_5=13\n"),
      ("designer for the difficulty is removed", "&des=A\n&des_4=B\n&des_5=C\n", (m) => m.withoutDesignerFor(5), "&des=A\n&des_4=B\n"),
      ("all entries are removed when a key is written twice", "&first=1\n&first_5=2\n&first_5=3\n", (m) => m.withoutFirstFor(5), "&first=1\n"),
      ("nothing is changed when the entry to remove is missing", "&first=1\n&lv_5=13", (m) => m.withoutFirstFor(5), "&first=1\n&lv_5=13"),
      ("first for all difficulties is removed", "&first=1\n&first_1=2\n&des_5=B\n&first_7=3\n&first_x=4\n", (m) => m.withoutFirstOverrides(), "&first=1\n&des_5=B\n&first_x=4\n"),
      ("designer for all difficulties is removed", "&des=A\n&des_1=B\n&first_5=2\n&des_7=C\n", (m) => m.withoutDesignerOverrides(), "&des=A\n&first_5=2\n"),

      // Insert
      ("new entry is inserted in the default order", "&title=A\n&first=1\n&lv_5=13\n&inote_5=1,\n", (m) => m.withLevel(6, "14"), "&title=A\n&first=1\n&lv_5=13\n&lv_6=14\n&inote_5=1,\n"),
      ("new entry is inserted before unknown entries", "&title=A\n&first=1\n&x=1\n&lv_5=13\n", (m) => m.withDesigner("C"), "&title=A\n&first=1\n&des=C\n&x=1\n&lv_5=13\n"),
      ("new entry for the difficulty is inserted after the common entries", "&first=1\n&des=A\n&lv_5=13\n", (m) => m.withFirst(2.5, difficulty: 5), "&first=1\n&des=A\n&first_5=2.5\n&lv_5=13\n"),
      ("order of existing entries is kept", "&artist=B\n&title=A\n&lv_5=13\n", (m) => m.withFirst(1.5), "&artist=B\n&title=A\n&first=1.5\n&lv_5=13\n"),
      ("first entry is inserted after the header", "memo\n&artist=B\n", (m) => m.withTitle("A"), "memo\n&title=A\n&artist=B\n"),
      ("line break is added when the last entry has no line break", "&title=A\n&lv_5=13", (m) => m.withNotes(5, "1,\nE"), "&title=A\n&lv_5=13\n&inote_5=1,\nE\n"),
      ("line break is added when the header has no line break", "memo", (m) => m.withTitle("A"), "memo\n&title=A\n"),
      ("entries are added to empty text in the default order", "", (m) => m.withClockCount("4").withArtist("B").withTitle("A"), "&title=A\n&artist=B\n&clock_count=4\n"),
    ];
    // dart format on

    for (final c in cases) {
      test(c.$1, () {
        expect(c.$3(.parse(c.$2)).toText(), c.$4);
      });
    }

    test("original maidata is not changed", () {
      final maidata = Maidata.parse("&title=A\n");
      maidata.withTitle("B");
      maidata.withArtist("C");
      expect(maidata.toText(), "&title=A\n");
    });
  });

  test("overrides have only the difficulties with their own value", () {
    final maidata = Maidata.parse(
      "&first=1\n&first_1=0\n&first_2=\n&first_3=abc\n&first_8=2\n&des=A\n&des_5=B\n&des_6=\n",
    );
    expect(maidata.firstOverrides, {1: 0, 3: null});
    expect(maidata.designerOverrides, {5: "B"});
  });

  test("difficulty out of range is rejected", () {
    final maidata = Maidata.parse("");
    for (final difficulty in [0, 8]) {
      expect(() => maidata.notesFor(difficulty), throwsArgumentError);
      expect(() => maidata.withNotes(difficulty, "1,"), throwsArgumentError);
      expect(() => maidata.withoutFirstFor(difficulty), throwsArgumentError);
    }
  });
}
