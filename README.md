# parakeet_ggml

Speech to text **on the device**, from Dart and Flutter, with the
[Parakeet](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v3) family of
models and its fine-tunes such as
[TranscribePsy2](https://huggingface.co/qvac/TranscribePsy2-250M-EU-sub-ggufs).
Nothing is sent anywhere: the audio and the text stay on the machine.

The engine is the Parakeet engine of
[qvac-fabric-speech.cpp](https://github.com/tetherto/qvac-fabric-speech.cpp)
(MIT), on the ggml of
[qvac-fabric-llm.cpp](https://github.com/tetherto/qvac-fabric-llm.cpp) (MIT).
A [native-assets build hook](https://dart.dev/tools/hooks) fetches both at
pinned commits (checked by SHA-256) and builds them with CMake for the
target: Android, iOS, Linux, macOS or Windows. No prebuilt binary is
downloaded. It runs on the CPU.

Made for the voice notes of [Cephal](https://github.com/cephal-dev/cephal).

## Use

```yaml
dependencies:
  parakeet_ggml:
    git:
      url: https://github.com/cephal-dev/parakeet_ggml.git
      ref: <commit>
```

```dart
import 'package:parakeet_ggml/parakeet_ggml.dart';

final engine = SpeechEngine.open('/path/to/model.gguf', threads: 4);
try {
  // Mono samples from -1 to 1, at 16 kHz.
  final text = engine.transcribe(samples);
} finally {
  engine.close();
}
```

The calls block: run them in an isolate (`Isolate.run`).

The engine gives the text without timing. `SpeechChunks.split` cuts a
16-bit recording in the middle of its pauses; transcribing piece by piece
gives each piece its time. It also helps a recording that changes language
between sentences: on FLEURS clips of one French and one English sentence,
TranscribePsy2-250M dropped one of the two languages in 14 clips out of 20
when given the whole clip, and in none when given the pieces.

## Models

Any GGUF the engine reads, for instance:

| Model | Languages | File |
|---|---|---|
| TranscribePsy2-250M-EU-sub (Apache-2.0) | nl, en, fr, de, it, pl, pt, es | `transcribepsy2-250m-eu-sub-q5_0-imat.gguf`, 221 MB |
| TranscribePsy2-0.6B (Apache-2.0) | the 25 European languages of Parakeet v3 | `transcribepsy2-0.6b-q4_0-imat.gguf`, 431 MB |

## Building

The first build compiles the engine and takes a few minutes; later builds
reuse it. It needs CMake (3.20 or later) and a C++17 compiler: the
Android NDK, Xcode, Visual Studio or the system's compiler on Linux. On
x86-64 the build uses AVX2 and FMA (x86-64-v3); on ARM64 the ARMv8 base.

## Tests

```bash
dart test
```

The transcription test runs when `PARAKEET_GGML_MODEL` names a GGUF model
and `PARAKEET_GGML_WAV` a 16 kHz mono 16-bit WAV of speech.
`tool/eval.dart` transcribes a folder of WAVs, whole or cut at pauses.

## License

MIT. The engine and ggml are MIT; each model has its own license.
