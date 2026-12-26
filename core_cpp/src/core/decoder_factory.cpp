/*
 * DecoderFactory.cpp - Creates appropriate decoder for file
 *
 * Strategy: Native (AudioCore) first, FFmpeg fallback
 *
 * License: GPL-3
 */

#include "core/i_audio_decoder.h"
#include <algorithm>

#ifdef USE_AUDIOCORE
#include "core/native_decoder.cpp"
#endif

#ifdef USE_FFMPEG_FALLBACK
#include "core/ffmpeg_decoder.cpp"
#endif

namespace arch {

std::unique_ptr<IAudioDecoder> DecoderFactory::create(const std::string& path) {
    /* Try native decoder first (MP3/FLAC/WAV) */
#ifdef USE_AUDIOCORE
    auto native = std::make_unique<NativeDecoder>();
    if (native->canDecode(path)) {
        if (native->open(path)) {
            return native;
        }
    }
#endif

    /* Fallback to FFmpeg for other formats */
#ifdef USE_FFMPEG_FALLBACK
    auto ffmpeg = std::make_unique<FFmpegDecoder>();
    if (ffmpeg->canDecode(path)) {
        if (ffmpeg->open(path)) {
            return ffmpeg;
        }
    }
#endif

    /* No decoder available */
    return nullptr;
}

std::unique_ptr<IAudioDecoder> DecoderFactory::createNative() {
#ifdef USE_AUDIOCORE
    return std::make_unique<NativeDecoder>();
#else
    return nullptr;
#endif
}

std::unique_ptr<IAudioDecoder> DecoderFactory::createFFmpeg() {
#ifdef USE_FFMPEG_FALLBACK
    return std::make_unique<FFmpegDecoder>();
#else
    return nullptr;
#endif
}

bool DecoderFactory::hasFFmpeg() {
#ifdef USE_FFMPEG_FALLBACK
    return true;
#else
    return false;
#endif
}

std::vector<std::string> DecoderFactory::getNativeFormats() {
#ifdef USE_AUDIOCORE
    return {"mp3", "flac", "wav"};
#else
    return {};
#endif
}

std::vector<std::string> DecoderFactory::getFFmpegFormats() {
#ifdef USE_FFMPEG_FALLBACK
    /* FFmpeg supports virtually all audio formats */
    return {
        "mp3", "flac", "wav", "ogg", "aac", "m4a", "wma",
        "ape", "opus", "webm", "mp4", "mka", "dsd", "dsf",
        "alac", "ac3", "dts", "truehd", "vorbis"
    };
#else
    return {};
#endif
}

} // namespace arch