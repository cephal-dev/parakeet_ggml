/// Speech to text on the device, through FFI: a C interface
/// (`src/parakeet_ggml.h`) over the Parakeet engine of
/// qvac-fabric-speech.cpp, which runs the Parakeet and TranscribePsy models
/// (GGUF).
@DefaultAsset('package:parakeet_ggml/parakeet_ggml.dart')
library;

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

export 'src/speech_chunks.dart';

@Native<Pointer<Void> Function(Pointer<Utf8>, Int32, Pointer<Utf8>, Int32)>(
  symbol: 'parakeet_ggml_open',
)
external Pointer<Void> _open(
  Pointer<Utf8> modelPath,
  int threads,
  Pointer<Utf8> error,
  int errorSize,
);

@Native<
  Pointer<Utf8> Function(
    Pointer<Void>,
    Pointer<Float>,
    Int32,
    Int32,
    Pointer<Utf8>,
    Int32,
  )
>(symbol: 'parakeet_ggml_transcribe')
external Pointer<Utf8> _transcribe(
  Pointer<Void> engine,
  Pointer<Float> samples,
  int count,
  int sampleRate,
  Pointer<Utf8> error,
  int errorSize,
);

@Native<Void Function(Pointer<Utf8>)>(symbol: 'parakeet_ggml_free_text')
external void _freeText(Pointer<Utf8> text);

@Native<Void Function(Pointer<Void>)>(symbol: 'parakeet_ggml_close')
external void _close(Pointer<Void> engine);

/// What the engine reported when it could not load or transcribe.
class SpeechEngineException implements Exception {
  const SpeechEngineException(this.message);

  final String message;

  @override
  String toString() => 'SpeechEngineException: $message';
}

/// One loaded model. Its calls block: run it in an isolate of its own.
class SpeechEngine {
  SpeechEngine._(this._handle);

  static const _errorSize = 512;

  Pointer<Void> _handle;

  /// Loads the GGUF model at [modelPath], with [threads] threads (0: the
  /// engine chooses). Throws [SpeechEngineException].
  static SpeechEngine open(String modelPath, {int threads = 0}) {
    final path = modelPath.toNativeUtf8();
    final error = calloc<Uint8>(_errorSize).cast<Utf8>();
    try {
      final handle = _open(path, threads, error, _errorSize);
      if (handle == nullptr) throw SpeechEngineException(error.toDartString());
      return SpeechEngine._(handle);
    } finally {
      calloc.free(path);
      calloc.free(error);
    }
  }

  /// The text of [samples], mono, from -1 to 1, at [sampleRate] Hz.
  /// Throws [SpeechEngineException].
  String transcribe(Float32List samples, {int sampleRate = 16000}) {
    if (_handle == nullptr) throw const SpeechEngineException('closed');
    if (samples.isEmpty) return '';
    final buffer = calloc<Float>(samples.length);
    final error = calloc<Uint8>(_errorSize).cast<Utf8>();
    try {
      buffer.asTypedList(samples.length).setAll(0, samples);
      final text = _transcribe(
        _handle,
        buffer,
        samples.length,
        sampleRate,
        error,
        _errorSize,
      );
      if (text == nullptr) throw SpeechEngineException(error.toDartString());
      try {
        return text.toDartString();
      } finally {
        _freeText(text);
      }
    } finally {
      calloc.free(buffer);
      calloc.free(error);
    }
  }

  /// Frees the model; the engine cannot be used after.
  void close() {
    if (_handle == nullptr) return;
    _close(_handle);
    _handle = nullptr;
  }
}
