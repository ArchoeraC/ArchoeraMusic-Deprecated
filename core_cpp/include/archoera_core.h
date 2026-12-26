#ifndef ARCHOERA_CORE_H
#define ARCHOERA_CORE_H

#ifdef _WIN32
    #ifdef ARCHOERA_CORE_EXPORTS
        #define ARCH_API __declspec(dllexport)
    #else
        #define ARCH_API __declspec(dllimport)
    #endif
#else
    #define ARCH_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

// Core initialization
ARCH_API int arch_core_init();
ARCH_API void arch_core_shutdown();

// Audio engine
ARCH_API int arch_audio_init();
ARCH_API int arch_audio_load(const char* path);
ARCH_API int arch_audio_play();
ARCH_API int arch_audio_pause();
ARCH_API int arch_audio_stop();
ARCH_API int arch_audio_seek(double position);
ARCH_API double arch_audio_get_position();
ARCH_API double arch_audio_get_duration();
ARCH_API int arch_audio_set_volume(double volume);
ARCH_API int arch_audio_set_rate(double rate);
ARCH_API void arch_audio_cleanup();

// Media scanner
ARCH_API int arch_scan_directory(const char* path);
ARCH_API int arch_get_media_count();
ARCH_API const char* arch_get_media_info(int index);

// Library management
ARCH_API int arch_add_to_library(const char* path);
ARCH_API int arch_remove_from_library(const char* path);
ARCH_API const char* arch_search_tracks(const char* query);

#ifdef __cplusplus
}
#endif

#endif // ARCHOERA_CORE_H
