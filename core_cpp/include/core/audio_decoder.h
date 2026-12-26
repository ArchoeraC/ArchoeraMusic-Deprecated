#ifndef AUDIO_DECODER_H
#define AUDIO_DECODER_H

#include <string>
#include <vector>
#include <cstdint>

namespace arch {

struct AudioFormat {
    int sampleRate;
    int channels;
    int bitsPerSample;
    std::string codec;
};

struct AudioFrame {
    std::vector<int16_t> data;
    int64_t timestamp;
    int sampleCount;
};

class AudioDecoder {
public:
    virtual ~AudioDecoder() = default;
    
    virtual bool open(const std::string& path) = 0;
    virtual void close() = 0;
    
    virtual AudioFormat getFormat() const = 0;
    virtual int64_t getDuration() const = 0;
    
    virtual bool decodeFrame(AudioFrame& frame) = 0;
    virtual bool seek(int64_t timestamp) = 0;
    
    static AudioDecoder* create(const std::string& path);
};

} // namespace arch

#endif // AUDIO_DECODER_H
