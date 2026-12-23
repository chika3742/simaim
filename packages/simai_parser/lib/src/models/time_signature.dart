import "chart_text_range.dart";

/// Time signature such as 3/4 or 6/8.
class TimeSignature {
  final int numerator;
  final int denominator;

  const new(this.numerator, this.denominator);
}

class TimeSignatureChange {
  final int segmentIndex;
  final TimeSignature signature;

  /// Where the `||@beat=` comment is written in the source.
  final ChartTextRange directiveRange;

  const new({required this.segmentIndex, required this.signature, required this.directiveRange});
}
