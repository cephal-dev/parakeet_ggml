# parakeet_ggml: a C interface over the Parakeet engine of
# qvac-fabric-speech.cpp (MIT) and the ggml of qvac-fabric-llm.cpp (MIT),
# both fetched at pinned commits. Built by hook/build.dart for each target;
# CPU only.
cmake_minimum_required(VERSION 3.20)
project(parakeet_ggml LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

include(FetchContent)
set(FETCHCONTENT_QUIET OFF)

# The ggml pinned by qvac-fabric-speech.cpp (GGML_REF of its whisper CI).
FetchContent_Declare(qvac_ggml
    URL https://github.com/tetherto/qvac-fabric-llm.cpp/archive/3cefcca8107194a372f015b13f27cd1aac301b67.tar.gz
    URL_HASH SHA256=639ed92f7358ac33a5a059413abd6594ec536a795740c947b139dc9dc75f7b3c
    DOWNLOAD_EXTRACT_TIMESTAMP ON
    SOURCE_SUBDIR do-not-configure)
FetchContent_Declare(qvac_speech
    URL https://github.com/tetherto/qvac-fabric-speech.cpp/archive/931b63be72e825671e3adc996139dd3a755d39a6.tar.gz
    URL_HASH SHA256=e7587fc306bfb56727f46a0091f215be6fffe0e9206b24437a4a1985a111e278
    DOWNLOAD_EXTRACT_TIMESTAMP ON
    SOURCE_SUBDIR do-not-configure)
FetchContent_MakeAvailable(qvac_ggml qvac_speech)

# Everything below links statically into the one shared library.
set(BUILD_SHARED_LIBS OFF)
set(GGML_STATIC ON CACHE BOOL "" FORCE)
set(GGML_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(GGML_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(GGML_BACKEND_DL OFF CACHE BOOL "" FORCE)
set(GGML_METAL OFF CACHE BOOL "" FORCE)
set(GGML_VULKAN OFF CACHE BOOL "" FORCE)
set(GGML_OPENCL OFF CACHE BOOL "" FORCE)
set(GGML_CUDA OFF CACHE BOOL "" FORCE)
set(GGML_BLAS OFF CACHE BOOL "" FORCE)
set(GGML_OPENMP OFF CACHE BOOL "" FORCE)
set(GGML_CCACHE OFF CACHE BOOL "" FORCE)
# A build for this machine only would not run elsewhere: the app is shipped.
set(GGML_NATIVE OFF CACHE BOOL "" FORCE)
add_subdirectory(${qvac_ggml_SOURCE_DIR}/ggml ggml EXCLUDE_FROM_ALL)

set(PARAKEET_BUILD_EXECUTABLES OFF CACHE BOOL "" FORCE)
set(PARAKEET_BUILD_TESTS OFF CACHE BOOL "" FORCE)
set(PARAKEET_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
set(PARAKEET_INSTALL OFF CACHE BOOL "" FORCE)
set(PARAKEET_CCACHE OFF CACHE BOOL "" FORCE)
set(PARAKEET_COREML OFF CACHE BOOL "" FORCE)
# OpenMP would need its runtime shipped next to the library (libomp.so on
# Android) and does not exist on iOS; ggml runs its own threads.
set(PARAKEET_OPENMP OFF CACHE BOOL "" FORCE)
add_subdirectory(${qvac_speech_SOURCE_DIR}/engines/parakeet parakeet EXCLUDE_FROM_ALL)

add_library(parakeet_ggml SHARED parakeet_ggml.cpp)
target_link_libraries(parakeet_ggml PRIVATE qvac-parakeet ggml)
set_target_properties(parakeet_ggml PROPERTIES
    CXX_VISIBILITY_PRESET hidden
    VISIBILITY_INLINES_HIDDEN ON)
if (ANDROID)
    # Pages of 16 KB (Google Play, Android 15).
    target_link_options(parakeet_ggml PRIVATE "-Wl,-z,max-page-size=16384")
endif()
if (CMAKE_SYSTEM_NAME STREQUAL "Linux")
    # Only our C interface leaves the library.
    target_link_options(parakeet_ggml PRIVATE "-Wl,--exclude-libs,ALL")
endif()

install(TARGETS parakeet_ggml
    LIBRARY DESTINATION lib
    RUNTIME DESTINATION lib
    ARCHIVE DESTINATION lib)
