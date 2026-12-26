# simai_parser

Dart porting of `maidata.txt` (maimai fan-made chart notations) parser

## Features

- Fully compliant with the official Simai specifications as of December 25, 2026.
- Only edited segments need to be parsed again.

## Usage

### maidata.txt keys

```dart
final maidata = Maidata.parse(text);
```

### Parse Chart

```dart
final (:segments, :errors, :timeSignatures) = scanChart(
  maidata.notesFor(difficulty) ?? "",
  maidata.firstFor(difficulty) ?? 0,
);

final results = segments.map(parseSegment).toList();
```

## Acknowledgments

- Celeca (https://x.com/formiku39854) - the author of Simai notations
- bbben (https://github.com/LingFeng-bbben) - the author of [MajdataView](https://github.com/LingFeng-bbben/MajdataView), which inspired this project

This project is not affiliated with SEGA or Celeca.
