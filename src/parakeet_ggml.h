// A small C interface over the Parakeet engine of qvac-fabric-speech.cpp,
// which runs the Parakeet and TranscribePsy speech models (GGUF). Read from
// Dart through FFI (lib/parakeet_ggml.dart).
#pragma once

#include <stdint.h>

#if defined(_WIN32)
#define PARAKEET_GGML_API __declspec(dllexport)
#else
#define PARAKEET_GGML_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef struct parakeet_ggml parakeet_ggml;

// Loads the GGUF model at `model_path`. `threads` <= 0 lets the engine
// choose. Returns NULL on failure, with the reason in `error` (at most
// `error_size` bytes, NUL included).
PARAKEET_GGML_API parakeet_ggml *parakeet_ggml_open(const char *model_path,
                                                   int32_t threads,
                                                   char *error,
                                                   int32_t error_size);

// The text of `n_samples` mono samples in [-1, 1] at `sample_rate` Hz
// (16000 for the TranscribePsy models), as UTF-8 to release with
// parakeet_ggml_free_text. Returns NULL on failure, with the reason in
// `error`.
PARAKEET_GGML_API char *parakeet_ggml_transcribe(parakeet_ggml *engine,
                                                 const float *samples,
                                                 int32_t n_samples,
                                                 int32_t sample_rate,
                                                 char *error,
                                                 int32_t error_size);

PARAKEET_GGML_API void parakeet_ggml_free_text(char *text);

// Asks a transcription running on another thread to stop soon.
PARAKEET_GGML_API void parakeet_ggml_cancel(parakeet_ggml *engine);

PARAKEET_GGML_API void parakeet_ggml_close(parakeet_ggml *engine);

#ifdef __cplusplus
}
#endif
