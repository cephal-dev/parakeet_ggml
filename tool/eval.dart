// Transcribes a folder of 16 kHz mono WAVs, whole or cut at pauses, and
// writes {file: {text, ms}} as JSON. Used to choose the pauses of
// SpeechChunks; not part of the app.
//
// dart run tool/eval.dart <model.gguf> <wav dir> <out.json> [whole|<pause ms>]
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:parakeet_ggml/parakeet_ggml.dart';

void main(List<String> args) {
  final engine = SpeechEngine.open(args[0], threads: 4);
  final chunked = args.length < 4 || args[3] != 'whole';
  final pause = Duration(
    milliseconds: args.length < 4 || !chunked ? 700 : int.parse(args[3]),
  );
  final out = <String, Object>{};
  final files =
      Directory(args[1])
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.wav'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final pcm = Int16List.sublistView(file.readAsBytesSync(), 44);
    Float32List floats(int from, int to) {
      final f = Float32List(to - from);
      for (var i = from; i < to; i++) {
        f[i - from] = pcm[i] / 32768;
      }
      return f;
    }

    final watch = Stopwatch()..start();
    final String text;
    if (chunked) {
      text = [
        for (final c in SpeechChunks.split(pcm, pause: pause))
          engine.transcribe(floats(c.start, c.end)).trim(),
      ].where((t) => t.isNotEmpty).join(' ');
    } else {
      text = engine.transcribe(floats(0, pcm.length)).trim();
    }
    out[file.uri.pathSegments.last] = {
      'text': text,
      'ms': watch.elapsedMilliseconds,
    };
  }
  engine.close();
  File(args[2]).writeAsStringSync(jsonEncode(out));
}
