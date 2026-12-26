/*
 * IAudioDecoder.h - Unified audio decoder interface
 *
 * Architecture: Custom decoder (AudioCore) first, FFmpeg fallback
 * Supports: MP3/FLAC/WAV (native), all other formats via FFmpeg
 *
 * License: GPL-3
 */

#ifndef I_AUDIO_DECODER_H
#define I_AUDIO_DECODER_H

#include <string>
#include <vector>
#include <cstdint>
#include <memory>

namespace arch {

/* Unified PCM output format */
struct AudioFrame {
    std::vector<float> samples;     /* Interleaved PCM [-1.0, 1.0] */
    uint64_t frameCount;            /* Samples per channel */
    uint32_t channels;
    uint32_t sampleRate;
    double timestamp;               /* Current position in seconds */
};

struct AudioInfo {
    uint32_t channels;
    uint32_t sampleRate;
    uint64_t totalFrames;           /* 0 if unknown/stream */
    double duration;                /* Seconds, -1 if unknown */
    std::string codec;              /* Decoder name */
    std::string format;             /* Container format */
};

/* Decoder type enumeration */
enum class DecoderType {
    Native,         /* AudioCore (minimp3/dr_flac/dr_wav) */
    FFmpeg,         /* FFmpeg libav* */
    Unknown
};

/* Unified decoder interface */
class IAudioDecoder {
public:
    virtual ~IAudioDecoder() = default;

    /* Check if this decoder can handle the file */
    virtual bool canDecode(const std::string& path) = 0;

    /* Open file for decoding */
    virtual bool open(const std::string& path) = 0;

    /* Get audio metadata */
    virtual AudioInfo getInfo() const = 0;

    /* Read next frame of PCM data */
    /* Returns: actual frames read, 0 on EOF, -1 on error */
    virtual int64_t readFrame(AudioFrame& frame, uint64_t requestFrames = 4096) = 0;

    /* Seek to position (seconds) */
    virtual bool seek(double seconds) = 0;

    /* Get current position (seconds) */
    virtual double tell() const = 0;

    /* Close and release resources */
    virtual void close() = 0;

    /* Get decoder type */
    virtual DecoderType getType() const = 0;

    /* Check if decoder is open */
    virtual bool isOpen() const = 0;
};

/* Decoder factory - creates appropriate decoder for file */
class DecoderFactory {
public:
    /* Create decoder for file (native first, FFmpeg fallback) */
    static std::unique_ptr<IAudioDecoder> create(const std::string& path);

    /* Create specific decoder type */
    static std::unique_ptr<IAudioDecoder> createNative();
    static std::unique_ptr<IAudioDecoder> createFFmpeg();

    /* Check if FFmpeg is available */
    static bool hasFFmpeg();

    /* Get supported formats for each decoder */
    static std::vector<std::string> getNativeFormats();
    static std::vector<std::string> getFFmpegFormats();
};

} // namespace arch

#endif // I_AUDIO_DECODER_H