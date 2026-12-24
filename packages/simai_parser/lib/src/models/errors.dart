import "package:equatable/equatable.dart";

import "chart_text_range.dart";

sealed class ChartError {
  final String message;

  const new({required this.message});
}

/// An error found while note parsing.
class NoteParseError extends ChartError with Equatable {
  const new({required super.message});

  @override
  List<Object?> get props => [message];
}

/// An error found outside of the notes.
class ChartScanError extends ChartError with Equatable {
  const new({required super.message});

  @override
  List<Object?> get props => [message];
}

/// An error with the range on the chart text.
class RangedChartError {
  final ChartTextRange range;
  final ChartError error;

  const new({required this.range, required this.error});
}
