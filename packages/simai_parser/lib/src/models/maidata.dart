import "package:collection/collection.dart";
import "package:equatable/equatable.dart";

import "../constants.dart";

final _defaultKeyOrder = [
  "title",
  "artist",
  "first",
  "des",
  "clock_count",
  for (final prefix in ["first", "des", "lv", "inote"])
    for (var i = 1; i <= maxDifficultyNumber; i++) "${prefix}_$i",
];

typedef _MaidataEntry = ({String key, String value, String trailingSpaces});

class Maidata with Equatable {
  /// Text before the first entry.
  final String header;

  final List<_MaidataEntry> _entries;

  @override
  List<Object?> get props => [header, _entries];

  const new _({required this.header, required this._entries});

  static final _entryPattern = RegExp(r"^&([^=\r\n]+)=", multiLine: true);

  factory Maidata.parse(String text) {
    final matches = _entryPattern.allMatches(text).toList();
    final entries = <_MaidataEntry>[];
    for (final (i, match) in matches.indexed) {
      final value = text.substring(
        matches[i].end,
        i < matches.length - 1 ? matches[i + 1].start : null,
      );
      entries.add((
        key: match.group(1)!,
        value: value.trimRight(),
        trailingSpaces: value.substring(value.trimRight().length),
      ));
    }
    final header = text.substring(0, matches.firstOrNull?.start);
    return ._(header: header, entries: entries);
  }

  void _checkDifficultyRange(int difficulty) {
    RangeError.checkValueInInterval(difficulty, 1, maxDifficultyNumber, "difficulty");
  }

  /// Prefers difficulty-specific keys like `&first_5=` over `&first=` unless it is empty. If
  /// both values are empty, returns `null`.
  String? _valueFor(String key, int difficulty, {bool allowFallback = true}) {
    _checkDifficultyRange(difficulty);

    for (final k in ["${key}_$difficulty", if (allowFallback) key]) {
      if (this[k] case final value? when value.trim().isNotEmpty) {
        return value;
      }
    }
    return null;
  }

  Map<int, String> _overridesOf(String key) => {
    for (var i = 1; i <= maxDifficultyNumber; i++) i: ?_valueFor(key, i, allowFallback: false),
  };

  Maidata _withValue(String key, String value) {
    final entries = [..._entries];
    final index = entries.lastIndexWhere((e) => e.key == key);
    if (index != -1) {
      final old = entries[index];
      entries[index] = (
        key: key,
        value: value.trimRight(), // otherwise line breaks pile up on every save
        trailingSpaces: old.trailingSpaces,
      );
    } else {
      final previous = entries.lastIndexWhere((e) => _defaultOrderOf(e.key) < _defaultOrderOf(key));
      entries.insert(previous + 1, (key: key, value: value.trimRight(), trailingSpaces: "\n"));
    }
    return ._(header: header, entries: entries);
  }

  Maidata _withValueFor(String key, int? difficulty, String value) {
    if (difficulty == null) {
      return _withValue(key, value);
    }
    _checkDifficultyRange(difficulty);
    return _withValue("${key}_$difficulty", value);
  }

  Maidata _withoutOverrides(String key) {
    final keys = {for (var i = 1; i <= maxDifficultyNumber; i++) "${key}_$i"};
    return ._(header: header, entries: _entries.where((e) => !keys.contains(e.key)).toList());
  }

  Maidata _withoutValueFor(String key, int difficulty) {
    _checkDifficultyRange(difficulty);
    return ._(
      header: header,
      entries: _entries.where((e) => "${key}_$difficulty" != e.key).toList(),
    );
  }

  int _defaultOrderOf(String key) {
    final index = _defaultKeyOrder.indexOf(key);
    return index == -1 ? _defaultKeyOrder.length : index;
  }

  double? _parseDouble(String text) {
    final value = double.tryParse(text);
    return value != null && value.isFinite ? value : null;
  }

  /// Returns 0 if no value is written, and `null` if the value is not a number.
  double? firstFor(int difficulty) => _parseDouble(_valueFor("first", difficulty) ?? "0");

  Map<int, double?> get firstOverrides =>
      _overridesOf("first").map((difficulty, text) => .new(difficulty, _parseDouble(text)));

  Maidata withFirst(double value, {int? difficulty}) =>
      _withValueFor("first", difficulty, value.toString());

  Maidata withoutFirstOverrides() => _withoutOverrides("first");

  Maidata withoutFirstFor(int difficulty) => _withoutValueFor("first", difficulty);

  String? designerFor(int difficulty) => _valueFor("des", difficulty);

  Map<int, String> get designerOverrides => _overridesOf("des");

  Maidata withDesigner(String value, {int? difficulty}) => _withValueFor("des", difficulty, value);

  Maidata withoutDesignerOverrides() => _withoutOverrides("des");

  Maidata withoutDesignerFor(int difficulty) => _withoutValueFor("des", difficulty);

  String? levelFor(int difficulty) => _valueFor("lv", difficulty, allowFallback: false);

  Maidata withLevel(int difficulty, String value) => _withValueFor("lv", difficulty, value);

  String? notesFor(int difficulty) => _valueFor("inote", difficulty, allowFallback: false);

  Maidata withNotes(int difficulty, String value) => _withValueFor("inote", difficulty, value);

  String? get title => this["title"];

  Maidata withTitle(String value) => _withValue("title", value);

  String? get artist => this["artist"];

  Maidata withArtist(String value) => _withValue("artist", value);

  String? get clockCount => this["clock_count"];

  Maidata withClockCount(String value) => _withValue("clock_count", value);

  String toText() {
    final text = StringBuffer(header);
    for (final (i, (:key, :value, :trailingSpaces)) in _entries.indexed) {
      final needsLineBreak = i == 0
          ? header.isNotEmpty && !header.endsWith("\n")
          : !_entries[i - 1].trailingSpaces.endsWith("\n");
      if (needsLineBreak) {
        text.write("\n");
      }
      text.write("&$key=$value$trailingSpaces");
    }
    return text.toString();
  }
}

extension on Maidata {
  String? operator [](String key) {
    return _entries.lastWhereOrNull((e) => e.key == key)?.value;
  }
}
