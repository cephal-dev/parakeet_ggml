import 'dart:math' as math;
import 'dart:typed_data';

import 'package:parakeet_ggml/parakeet_ggml.dart';
import 'package:test/test.dart';

/// [parts] of (seconds, loud) at 16 kHz: a 200 Hz tone, or a faint hiss.
Int16List _audio(List<(double, bool)> parts) {
  final random = math.Random(1);
  final samples = <int>[];
  for (final (seconds, loud) in parts) {
    final n = (seconds * 16000).round();
    for (var i = 0; i < n; i++) {
      samples.add(
        loud
            ? (8000 * math.sin(2 * math.pi * 200 * i / 16000)).round()
            : random.nextInt(21) - 10,
      );
    }
  }
  return Int16List.fromList(samples);
}

double _seconds(int sample) => sample / 16000;

void main() {
  test('cuts in the middle of each long pause, covering everything', () {
    final audio = _audio([
      (0.5, false),
      (2, true),
      (1, false),
      (2, true),
      (0.5, false),
    ]);
    final chunks = SpeechChunks.split(audio);
    expect(chunks, hasLength(2));
    expect(chunks.first.start, 0);
    expect(chunks.last.end, audio.length);
    expect(chunks.first.end, chunks.last.start);
    expect(_seconds(chunks.first.end), closeTo(3, 0.05));
    expect(_seconds(chunks.first.speechStart), closeTo(0.5, 0.05));
    expect(_seconds(chunks.first.speechEnd), closeTo(2.5, 0.05));
    expect(_seconds(chunks.last.speechStart), closeTo(3.5, 0.05));
    expect(_seconds(chunks.last.speechEnd), closeTo(5.5, 0.05));
  });

  test('a short pause does not cut, unless the piece is long', () {
    final short = _audio([(2, true), (0.4, false), (2, true)]);
    expect(SpeechChunks.split(short), hasLength(1));

    final long = _audio([(26, true), (0.4, false), (2, true)]);
    expect(SpeechChunks.split(long), hasLength(2));
  });

  test('a recording of one level stays whole', () {
    final hiss = _audio([(3, false)]);
    expect(SpeechChunks.split(hiss), [
      SpeechChunk(0, hiss.length, 0, hiss.length),
    ]);
    expect(SpeechChunks.split(Int16List(0)), isEmpty);
  });

  test('a quiet speaker is cut as a loud one', () {
    final loud = _audio([(1, true), (1, false), (1, true)]);
    final quiet = Int16List.fromList([for (final s in loud) s ~/ 50]);
    expect(SpeechChunks.split(quiet), hasLength(2));
  });
}
