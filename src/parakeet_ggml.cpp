#include "parakeet_ggml.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <exception>
#include <memory>
#include <string>

#include "parakeet/engine.h"
#include "parakeet/log.h"

struct parakeet_ggml {
    std::unique_ptr<parakeet::Engine> engine;
};

namespace {

void write_error(char *error, int32_t error_size, const char *message) {
    if (error == nullptr || error_size <= 0) return;
    std::strncpy(error, message, static_cast<size_t>(error_size) - 1);
    error[error_size - 1] = '\0';
}

// The engine logs every step to stderr; only warnings and errors are kept.
void quiet_log(ggml_log_level level, const char *text, void *) {
    if (level == GGML_LOG_LEVEL_WARN || level == GGML_LOG_LEVEL_ERROR) {
        std::fputs(text, stderr);
    }
}

}  // namespace

extern "C" {

parakeet_ggml *parakeet_ggml_open(const char *model_path, int32_t threads,
                                  char *error, int32_t error_size) {
    try {
        parakeet_log_set(quiet_log, nullptr);
        parakeet::EngineOptions options;
        options.model_gguf_path = model_path;
        options.n_threads = threads > 0 ? threads : 0;
        options.backend = "cpu";
        auto handle = std::make_unique<parakeet_ggml>();
        handle->engine = std::make_unique<parakeet::Engine>(options);
        if (!handle->engine->is_transcription_model()) {
            write_error(error, error_size, "not a transcription model");
            return nullptr;
        }
        return handle.release();
    } catch (const std::exception &e) {
        write_error(error, error_size, e.what());
    } catch (...) {
        write_error(error, error_size, "unknown error");
    }
    return nullptr;
}

char *parakeet_ggml_transcribe(parakeet_ggml *engine, const float *samples,
                               int32_t n_samples, int32_t sample_rate,
                               char *error, int32_t error_size) {
    if (engine == nullptr || engine->engine == nullptr) {
        write_error(error, error_size, "engine closed");
        return nullptr;
    }
    try {
        const auto result =
            engine->engine->transcribe_samples(samples, n_samples, sample_rate);
        char *text = static_cast<char *>(std::malloc(result.text.size() + 1));
        if (text == nullptr) {
            write_error(error, error_size, "out of memory");
            return nullptr;
        }
        std::memcpy(text, result.text.c_str(), result.text.size() + 1);
        return text;
    } catch (const std::exception &e) {
        write_error(error, error_size, e.what());
    } catch (...) {
        write_error(error, error_size, "unknown error");
    }
    return nullptr;
}

void parakeet_ggml_free_text(char *text) { std::free(text); }

void parakeet_ggml_cancel(parakeet_ggml *engine) {
    if (engine != nullptr && engine->engine != nullptr) engine->engine->cancel();
}

void parakeet_ggml_close(parakeet_ggml *engine) { delete engine; }

}  // extern "C"
