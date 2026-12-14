import 'dart:math' as math;
import 'dart:typed_data';

/// One piece of a recording, in samples: [start] included, [end] excluded.
/// [speechStart] and [speechEnd] bound what is louder than the pauses in
/// it, the whole piece when nothing is.
class SpeechChunk {
  const SpeechChunk(this.start, this.end, this.speechStart, this.speechEnd);

  final int start;
  final int end;
  final int speechStart;
  final int speechEnd;

  @override
  bool operator ==(Object other) =>
      other is SpeechChunk &&
      other.start == start &&
      other.end == end &&
      other.speechStart == speechStart &&
      other.speechEnd == speechEnd;

  @override
  int get hashCode => Object.hash(start, end, speechStart, speechEnd);

  @override
  String toString() => 'SpeechChunk($start, $end, $speechStart, $speechEnd)';
}

/// Cuts a recording in the middle of its pauses. The engine gives text
/// without timing: transcribing piece by piece gives each piece its time,
/// so that a long pause still starts a new paragraph. The pieces cover the
/// whole recording, so that a pause misjudged loses no word.
class SpeechChunks {
  /// The length of one frame whose loudness is measured.
  static const frame = Duration(milliseconds: 30);

  /// Below this distance between the quiet and the loud frames, speech is
  /// not told from the room and the recording stays one piece.
  static const minRange = 12.0;

  /// The pieces of [samples] (mono, 16-bit, at [sampleRate] Hz), cut at
  /// pauses of at least [pause]; a piece longer than [longPiece] is also
  /// cut at its next pause of at least [shortPause].
  static List<SpeechChunk> split(
    Int16List samples, {
    int sampleRate = 16000,
    Duration pause = const Duration(milliseconds: 700),
    Duration shortPause = const Duration(milliseconds: 300),
    Duration longPiece = const Duration(seconds: 25),
  }) {
    if (samples.isEmpty) return const [];
    final frameLength = math.max(
      1,
      sampleRate * frame.inMicroseconds ~/ 1000000,
    );
    final frames = (samples.length + frameLength - 1) ~/ frameLength;
    final loudness = Float64List(frames);
    for (var f = 0; f < frames; f++) {
      final from = f * frameLength;
      final to = math.min(samples.length, from + frameLength);
      var sum = 0.0;
      for (var i = from; i < to; i++) {
        sum += samples[i] * samples[i];
      }
      loudness[f] = _decibels(math.sqrt(sum / (to - from)) / 32768);
    }
    final threshold = _threshold(loudness);
    final whole = [SpeechChunk(0, samples.length, 0, samples.length)];
    if (threshold == null) return whole;
    final voiced = [for (final l in loudness) l > threshold];

    int framesOf(Duration d) =>
        (d.inMicroseconds / frame.inMicroseconds).ceil();
    final pauseFrames = framesOf(pause);
    final shortPauseFrames = framesOf(shortPause);
    final longFrames = framesOf(longPiece);

    // Cut in the middle of each pause that qualifies.
    final cuts = <int>[0];
    var pieceStart = 0; // first frame of the piece
    var quietFrom = -1; // first silent frame of the current pause
    for (var f = 0; f <= frames; f++) {
      final silent = f < frames && !voiced[f];
      if (silent) {
        if (quietFrom < 0) quietFrom = f;
        continue;
      }
      if (quietFrom > pieceStart) {
        final length = f - quietFrom;
        final long = quietFrom - pieceStart >= longFrames;
        final atEnd = f == frames;
        if (!atEnd &&
            (length >= pauseFrames || (long && length >= shortPauseFrames))) {
          final cut = quietFrom + length ~/ 2;
          cuts.add(cut);
          pieceStart = cut;
        }
      }
      quietFrom = -1;
    }
    cuts.add(frames);

    final pieces = <SpeechChunk>[];
    for (var i = 0; i + 1 < cuts.length; i++) {
      final from = cuts[i];
      final to = cuts[i + 1];
      if (to <= from) continue;
      var first = from;
      while (first < to && !voiced[first]) {
        first++;
      }
      var last = to - 1;
      while (last >= first && !voiced[last]) {
        last--;
      }
      final start = from * frameLength;
      final end = math.min(samples.length, to * frameLength);
      pieces.add(
        first >= to
            ? SpeechChunk(start, end, start, end)
            : SpeechChunk(
                start,
                end,
                first * frameLength,
                math.min(samples.length, (last + 1) * frameLength),
              ),
      );
    }
    return pieces;
  }

  static double _decibels(double level) =>
      20 * math.log(math.max(level, 1e-9)) / math.ln10;

  /// A level between the quietest frames and the loudest, nearer the
  /// quiet ones; null when they are too close to tell speech from silence.
  /// The quietest are taken low, as one who speaks on pauses little; and
  /// never below a quiet room, as digital silence is far below it.
  static double? _threshold(Float64List loudness) {
    final sorted = Float64List.fromList(loudness)..sort();
    final floor = math.max(-80.0, sorted[sorted.length ~/ 100]);
    final peak = sorted[sorted.length - 1 - sorted.length ~/ 100];
    if (peak - floor < minRange) return null;
    return floor + (peak - floor) * 0.3;
  }
}
