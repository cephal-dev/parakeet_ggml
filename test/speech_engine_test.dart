import 'dart:io';
import 'dart:typed_data';

import 'package:parakeet_ggml/parakeet_ggml.dart';
import 'package:test/test.dart';

/// Runs only with a TranscribePsy GGUF in PARAKEET_GGML_MODEL and a 16 kHz
/// mono 16-bit WAV of speech in PARAKEET_GGML_WAV.
void main() {
  final model = Platform.environment['PARAKEET_GGML_MODEL'];
  final wav = Platform.environment['PARAKEET_GGML_WAV'];

  test('a model that is not there is an error', () {
    expect(
      () => SpeechEngine.open('/nowhere/model.gguf'),
      throwsA(isA<SpeechEngineException>()),
    );
  });

  test('transcribes speech', () {
    final engine = SpeechEngine.open(model!, threads: 4);
    addTearDown(engine.close);
    final bytes = File(wav!).readAsBytesSync();
    final pcm = Int16List.sublistView(bytes, 44);
    final samples = Float32List(pcm.length);
    for (var i = 0; i < pcm.length; i++) {
      samples[i] = pcm[i] / 32768;
    }
    expect(engine.transcribe(samples).trim(), isNotEmpty);
    expect(engine.transcribe(Float32List(0)), isEmpty);
  }, skip: model == null || wav == null ? 'no model or WAV given' : false);
}
