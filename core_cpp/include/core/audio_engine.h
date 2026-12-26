#ifndef AUDIO_ENGINE_H
#define AUDIO_ENGINE_H

#include <string>
#include <memory>

namespace arch {

enum class AudioState {
    Idle,
    Loading,
    Playing,
    Paused,
    Stopped,
    Error
};

enum class AudioError {
    None,
    FileNotFound,
    UnsupportedFormat,
    DecodeError,
    OutputError
};

class AudioEngine {
public:
    static AudioEngine& getInstance();
    
    bool initialize();
    void shutdown();
    
    AudioError load(const std::string& path);
    AudioError play();
    AudioError pause();
    AudioError stop();
    AudioError seek(double position);
    
    double getPosition() const;
    double getDuration() const;
    
    AudioError setVolume(double volume);
    AudioError setRate(double rate);
    
    AudioState getState() const;
    AudioError getLastError() const;
    
private:
    AudioEngine() = default;
    ~AudioEngine() = default;
    AudioEngine(const AudioEngine&) = delete;
    AudioEngine& operator=(const AudioEngine&) = delete;
    
    class Impl;
    std::unique_ptr<Impl> pImpl;
};

} // namespace arch

#endif // AUDIO_ENGINE_H
