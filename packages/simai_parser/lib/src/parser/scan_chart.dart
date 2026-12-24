import "../constants.dart";
import "../models/errors.dart";
import "../models/segment.dart";
import "../models/time_signature.dart";

typedef ChartScanResult = ({
  List<Segment> segments,
  List<RangedChartError> errors,
  List<TimeSignatureChange> timeSignatures,
});

ChartScanResult scanChart(String text, double first) {
  // state
  double? bpm;
  var time = first;
  int? noteStart;
  double divisor = defaultDivisor; // ignored when `fixedInterval` is set
  double? fixedInterval;
  var hSpeedFactor = 1.0;
  var bpmErrorIsReported = false;
  int? noteEnd;
  final notes = StringBuffer();
  final segments = <Segment>[];
  final timeSignatures = <TimeSignatureChange>[];
  final errors = <RangedChartError>[];

  void addError(int start, int end, String message) {
    errors.add(
      .new(
        range: .new(start: start, end: end),
        error: ChartScanError(message: message),
      ),
    );
  }

  bool isDigitAt(int pos) {
    if (pos >= text.length) {
      return false;
    }
    final c = text.codeUnitAt(pos);
    return c >= 0x30 && c <= 0x39;
  }

  var cur = 0;

  // Reads a number after the current cursor and advance the cursor.
  double? parseNumberAndAdvance({
    required String closingToken,
    required int start,
    required String description,
    bool allowNegative = false,
  }) {
    final (:value, :end) = _readNumber(text, start, allowNegative: allowNegative);
    final isClosed = end < text.length && text[end] == closingToken;
    void advanceCursor() => cur = isClosed ? end + 1 : end;

    if (value == null || (!allowNegative && value <= 0)) {
      addError(cur, end, "Invalid $description");
      advanceCursor();
      return null;
    }
    if (!isClosed) {
      addError(cur, end, "'$closingToken' is expected");
    }
    advanceCursor();
    return value;
  }

  void reportErrorIfNotesRemaining() {
    if (noteEnd case final end?) {
      addError(end - 1, end, "',' is expected.");
      noteEnd = null;
    }
  }

  scan:
  while (cur < text.length) {
    switch (text[cur]) {
      case " " || "\t" || "\n" || "\r":
        cur++;
      case "|" when text.startsWith("||", cur):
        final newline = text.indexOf("\n", cur + 2);
        final lineEnd = newline == -1 ? text.length : newline;
        final contentEnd = cur + text.substring(cur, lineEnd).trimRight().length;
        final content = text.substring(cur + 2, contentEnd).trim();
        if (content.startsWith("@beat")) {
          final timeSignature = _parseTimeSignature(content);
          if (timeSignature == null) {
            addError(cur, contentEnd, "Invalid time signature. Expected format: ||@beat=3/4");
          } else {
            timeSignatures.add(
              .new(
                segmentIndex: segments.length,
                signature: timeSignature,
                directiveRange: .new(start: cur, end: contentEnd),
              ),
            );
          }
        }
        cur = lineEnd;
      case "(":
        reportErrorIfNotesRemaining();
        final newBpm = parseNumberAndAdvance(closingToken: ")", start: cur + 1, description: "BPM");
        if (newBpm != null) {
          bpm = newBpm;
        }
      case "{":
        reportErrorIfNotesRemaining();
        final (numOffset, isFixed) = text.startsWith("{#", cur)
            ? (cur + 2, true)
            : (cur + 1, false);
        final newValue = parseNumberAndAdvance(
          closingToken: "}",
          start: numOffset,
          description: "divisor",
        );
        if (newValue == null) {
          continue;
        }
        if (isFixed) {
          fixedInterval = newValue;
        } else {
          divisor = newValue;
          fixedInterval = null;
        }
      case "<" when text.startsWith("<HS*", cur):
        reportErrorIfNotesRemaining();
        final newHSpeedFactor = parseNumberAndAdvance(
          closingToken: ">",
          start: cur + 4,
          description: "HS",
          allowNegative: true,
        );
        if (newHSpeedFactor != null) {
          hSpeedFactor = newHSpeedFactor;
        }
      case ",":
        segments.add(
          .new(
            time: time,
            bpm: bpm,
            hSpeedFactor: hSpeedFactor,
            notes: notes.toString(),
            range: .new(start: noteStart ?? cur, end: cur + 1),
          ),
        );
        notes.clear();

        final interval =
            fixedInterval ?? (bpm == null ? null : secondsPerMinute / bpm * beatUnit / divisor);
        if (interval == null) {
          if (!bpmErrorIsReported) {
            addError(cur, cur + 1, "BPM is not set at this segment.");
            bpmErrorIsReported = true;
          }
        } else {
          time += interval;
        }
        cur++;
        noteStart = null;
        noteEnd = null;
      case "E" when !isDigitAt(cur + 1):
        break scan;
      default:
        noteStart ??= cur;
        notes.write(text[cur]);
        cur++;
        noteEnd = cur;
    }
  }

  reportErrorIfNotesRemaining();

  return (segments: segments, timeSignatures: timeSignatures, errors: errors);
}

({double? value, int end}) _readNumber(String text, int start, {bool allowNegative = false}) {
  // '0'-'9' or '.'
  bool isNumberChar(int c) => (c >= 0x30 && c <= 0x39) || c == 0x2E || (allowNegative && c == 0x2D);

  var cur = start;
  while (cur < text.length && isNumberChar(text.codeUnitAt(cur))) {
    cur++;
  }
  return (value: double.tryParse(text.substring(start, cur)), end: cur);
}

TimeSignature? _parseTimeSignature(String directive) {
  final match = RegExp(r"^@beat=(\d{1,3}) */ *(\d{1,3})$").firstMatch(directive);
  if (match == null) {
    return null;
  }
  final numerator = int.parse(match[1]!);
  final denominator = int.parse(match[2]!);
  if (numerator == 0 || denominator == 0) {
    return null;
  }
  return TimeSignature(numerator, denominator);
}
