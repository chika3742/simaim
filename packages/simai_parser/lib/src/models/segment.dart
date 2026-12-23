import "chart_text_range.dart";

/// One comma-separated segment of a chart.
class Segment {
  /// Seconds from the start of the track, `&first` included.
  final double time;

  /// BPM at the segment.
  final double? bpm;

  /// Note speed factor. This can be zero or a negative value.
  final double hSpeedFactor;

  /// Text range in the maidata text (from the start of the note to the closing comma).
  final ChartTextRange range;

  /// Note text without spaces, newlines and comments. Empty string if none.
  final String notes;

  const new({
    required this.time,
    required this.bpm,
    required this.hSpeedFactor,
    required this.range,
    required this.notes,
  });
}
