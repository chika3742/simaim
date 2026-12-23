import "chart_text_range.dart";

class ChartParseError {
  final String message;

  const new({required this.message});

  @override
  String toString() {
    return "ChartParseError: $message";
  }

  @override
  bool operator ==(Object other) => other is ChartParseError && message == other.message;

  @override
  int get hashCode => message.hashCode;
}

/// A problem found at [range] of the source.
class ChartScanError {
  /// The range of the source text that has an issue.
  final ChartTextRange range;

  /// An Error message.
  final String message;

  const new({required this.range, required this.message});
}
