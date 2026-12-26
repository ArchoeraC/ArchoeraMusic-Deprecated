/*
 * NativeDecoder.cpp - AudioCore-based decoder (primary)
 *
 * Uses minimp3/dr_flac/dr_wav for MP3/FLAC/WAV
 * Output: Interleaved float PCM
 *
 * License: GPL-3
 */

#ifdef USE_AUDIOCORE

#include "core/i_audio_decoder.h"
#include "audio_core.h"
#include <cstring>

namespace arch {

class NativeDecoder : public IAudioDecoder {
public:
    NativeDecoder();
    ~NativeDecoder() override;

    bool canDecode(const std::string& path) override;
    bool open(const std::string& path) override;
    AudioInfo getInfo() const override;
    int64_t readFrame(AudioFrame& frame, uint64_t requestFrames = 4096) override;
    bool seek(double seconds) override;
    double tell() const override;
    void close() override;
    DecoderType getType() const override { return DecoderType::Native; }
    bool isOpen() const override { return m_isOpen; }

private:
    AudioDecoder* m_decoder = nullptr;
    AudioInfo    m_info;
    bool         m_isOpen = false;
    std::string  m_path;
};

NativeDecoder::NativeDecoder() {
    m_info.channels = 0;
    m_info.sampleRate = 0;
    m_info.totalFrames = 0;
    m_info.duration = -1;
}

NativeDecoder::~NativeDecoder() {
    close();
}

bool NativeDecoder::canDecode(const std::string& path) {
    /* Check file extension for supported formats */
    std::string ext;
    size_t dot = path.find_last_of('.');
    if (dot != std::string::npos) {
        ext = path.substr(dot + 1);
        /* Convert to lowercase */
        for (char& c : ext) c = tolower(c);
    }

    /* AudioCore supports: MP3, FLAC, WAV */
    if (ext == "mp3" || ext == "flac" || ext == "wav") {
        return true;
    }

    /* Try to open and check */
    AudioDecoder* testDecoder = nullptr;
    AudioError err = audio_decoder_open(path.c_str(), &testDecoder);
    if (err == AUDIO_OK && testDecoder) {
        audio_decoder_close(testDecoder);
        return true;
    }

    return false;
}

bool NativeDecoder::open(const std::string& path) {
    if (m_isOpen) close();

    AudioError err = audio_decoder_open(path.c_str(), &m_decoder);
    if (err != AUDIO_OK || !m_decoder) {
        return false;
    }

    /* Get audio info from AudioCore */
    ::AudioInfo coreInfo;  // Use global namespace for AudioCore's AudioInfo
    audio_decoder_get_info(m_decoder, &coreInfo);

    m_info.channels = coreInfo.channels;
    m_info.sampleRate = coreInfo.sample_rate;      // Convert from AudioCore naming
    m_info.totalFrames = coreInfo.total_frames;    // Convert from AudioCore naming
    m_info.duration = coreInfo.duration;

    /* Determine format from extension */
    size_t dot = path.find_last_of('.');
    if (dot != std::string::npos) {
        std::string ext = path.substr(dot + 1);
        for (char& c : ext) c = tolower(c);
        m_info.format = ext;
        if (ext == "mp3") m_info.codec = "minimp3";
        else if (ext == "flac") m_info.codec = "dr_flac";
        else if (ext == "wav") m_info.codec = "dr_wav";
    }

    m_path = path;
    m_isOpen = true;
    return true;
}

AudioInfo NativeDecoder::getInfo() const {
    return m_info;
}

int64_t NativeDecoder::readFrame(AudioFrame& frame, uint64_t requestFrames) {
    if (!m_isOpen || !m_decoder) return -1;

    frame.channels = m_info.channels;
    frame.sampleRate = m_info.sampleRate;
    frame.samples.resize(requestFrames * m_info.channels);

    uint64_t read = audio_decoder_read(m_decoder, frame.samples.data(), requestFrames);
    frame.frameCount = read;

    if (read == 0) {
        /* EOF */
        return 0;
    }

    /* Update timestamp */
    uint64_t currentFrame = audio_decoder_tell(m_decoder);
    frame.timestamp = static_cast<double>(currentFrame) / m_info.sampleRate;

    return static_cast<int64_t>(read);
}

bool NativeDecoder::seek(double seconds) {
    if (!m_isOpen || !m_decoder) return false;

    uint64_t targetFrame = static_cast<uint64_t>(seconds * m_info.sampleRate);
    AudioError err = audio_decoder_seek(m_decoder, targetFrame);
    return err == AUDIO_OK;
}

double NativeDecoder::tell() const {
    if (!m_isOpen || !m_decoder) return -1;

    uint64_t currentFrame = audio_decoder_tell(m_decoder);
    return static_cast<double>(currentFrame) / m_info.sampleRate;
}

void NativeDecoder::close() {
    if (m_decoder) {
        audio_decoder_close(m_decoder);
        m_decoder = nullptr;
    }
    m_isOpen = false;
}

} // namespace arch

#endif // USE_AUDIOCORE