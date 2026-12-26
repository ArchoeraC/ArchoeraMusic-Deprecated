#include "archoera_core.h"
#include "core/audio_engine.h"
#include "core/media_scanner.h"
#include "core/library_manager.h"
#include "utils/logger.h"
#include "utils/file_utils.h"

using namespace arch;

// Core initialization
ARCH_API int arch_core_init() {
    LOG_INFO("Initializing Archoera Core");
    return 0;
}

ARCH_API void arch_core_shutdown() {
    LOG_INFO("Shutting down Archoera Core");
    AudioEngine::getInstance().shutdown();
}

// Audio engine wrappers
ARCH_API int arch_audio_init() {
    return AudioEngine::getInstance().initialize() ? 0 : -1;
}

ARCH_API int arch_audio_load(const char* path) {
    return static_cast<int>(AudioEngine::getInstance().load(path));
}

ARCH_API int arch_audio_play() {
    return static_cast<int>(AudioEngine::getInstance().play());
}

ARCH_API int arch_audio_pause() {
    return static_cast<int>(AudioEngine::getInstance().pause());
}

ARCH_API int arch_audio_stop() {
    return static_cast<int>(AudioEngine::getInstance().stop());
}

ARCH_API int arch_audio_seek(double position) {
    return static_cast<int>(AudioEngine::getInstance().seek(position));
}

ARCH_API double arch_audio_get_position() {
    return AudioEngine::getInstance().getPosition();
}

ARCH_API double arch_audio_get_duration() {
    return AudioEngine::getInstance().getDuration();
}

ARCH_API int arch_audio_set_volume(double volume) {
    return static_cast<int>(AudioEngine::getInstance().setVolume(volume));
}

ARCH_API int arch_audio_set_rate(double rate) {
    return static_cast<int>(AudioEngine::getInstance().setRate(rate));
}

ARCH_API void arch_audio_cleanup() {
    AudioEngine::getInstance().shutdown();
}

// Media scanner wrappers
ARCH_API int arch_scan_directory(const char* path) {
    auto scanner = std::unique_ptr<MediaScanner>(MediaScanner::create());
    if (!scanner) return -1;
    
    return scanner->scanDirectory(path, [](const MediaInfo& info) {
        // Process scanned media
    }) ? 0 : -1;
}

ARCH_API int arch_get_media_count() {
    auto library = std::unique_ptr<LibraryManager>(LibraryManager::create());
    if (!library) return -1;
    
    return library->getMediaCount();
}

ARCH_API const char* arch_get_media_info(int index) {
    // TODO: Implement proper media info retrieval
    static std::string info;
    info = "{}";
    return info.c_str();
}

// Library management wrappers
ARCH_API int arch_add_to_library(const char* path) {
    auto library = std::unique_ptr<LibraryManager>(LibraryManager::create());
    if (!library) return -1;
    
    MediaInfo info;
    info.path = path;
    return library->addMedia(info) ? 0 : -1;
}

ARCH_API int arch_remove_from_library(const char* path) {
    auto library = std::unique_ptr<LibraryManager>(LibraryManager::create());
    if (!library) return -1;
    
    return library->removeMedia(path) ? 0 : -1;
}

ARCH_API const char* arch_search_tracks(const char* query) {
    // TODO: Implement proper search
    static std::string results;
    results = "[]";
    return results.c_str();
}
