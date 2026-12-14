## 0.1.0

- First version: `SpeechEngine` (open a GGUF model, transcribe mono float
  samples, close) over a C interface to the Parakeet engine of
  qvac-fabric-speech.cpp, built by a native-assets hook; `SpeechChunks` to
  cut a recording at its pauses.
