/*
 * FFmpegDecoder.cpp - FFmpeg-based audio decoder (fallback)
 *
 * Uses libavformat/libavcodec/libswresample to decode any format
 * Output: Interleaved float PCM
 *
 * License: GPL-3
 */

#ifdef USE_FFMPEG_FALLBACK

#include "core/i_audio_decoder.h"
#include <mutex>

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libswresample/swresample.h>
#include <libavutil/avutil.h>
#include <libavutil/opt.h>
}

namespace arch {

class FFmpegDecoder : public IAudioDecoder {
public:
    FFmpegDecoder();
    ~FFmpegDecoder() override;

    bool canDecode(const std::string& path) override;
    bool open(const std::string& path) override;
    AudioInfo getInfo() const override;
    int64_t readFrame(AudioFrame& frame, uint64_t requestFrames = 4096) override;
    bool seek(double seconds) override;
    double tell() const override;
    void close() override;
    DecoderType getType() const override { return DecoderType::FFmpeg; }
    bool isOpen() const override { return m_isOpen; }

private:
    bool initResampler();
    void flushBuffers();
    int decodePacket(AVPacket* packet);

    AVFormatContext* m_fmtCtx = nullptr;
    AVCodecContext*  m_codecCtx = nullptr;
    SwrContext*      m_swrCtx = nullptr;
    int              m_audioStreamIdx = -1;
    bool             m_isOpen = false;

    uint32_t m_channels = 2;
    uint32_t m_sampleRate = 44100;
    uint64_t m_totalFrames = 0;
    double   m_duration = -1;

    AVFrame*         m_frame = nullptr;
    AVPacket*        m_packet = nullptr;
    std::vector<float> m_tempBuffer;

    std::mutex m_mutex;
};

FFmpegDecoder::FFmpegDecoder() {
    m_frame = av_frame_alloc();
    m_packet = av_packet_alloc();
}

FFmpegDecoder::~FFmpegDecoder() {
    close();
    if (m_frame) av_frame_free(&m_frame);
    if (m_packet) av_packet_free(&m_packet);
}

bool FFmpegDecoder::canDecode(const std::string& path) {
    /* FFmpeg can decode anything it has codecs for */
    AVFormatContext* fmtCtx = nullptr;
    int ret = avformat_open_input(&fmtCtx, path.c_str(), nullptr, nullptr);
    if (ret != 0) return false;

    ret = avformat_find_stream_info(fmtCtx, nullptr);
    if (ret < 0) {
        avformat_close_input(&fmtCtx);
        return false;
    }

    /* Check if there's an audio stream */
    bool hasAudio = false;
    for (unsigned i = 0; i < fmtCtx->nb_streams; i++) {
        if (fmtCtx->streams[i]->codecpar->codec_type == AVMEDIA_TYPE_AUDIO) {
            hasAudio = true;
            break;
        }
    }

    avformat_close_input(&fmtCtx);
    return hasAudio;
}

bool FFmpegDecoder::open(const std::string& path) {
    std::lock_guard<std::mutex> lock(m_mutex);

    if (m_isOpen) close();

    /* Open input file */
    int ret = avformat_open_input(&m_fmtCtx, path.c_str(), nullptr, nullptr);
    if (ret != 0) {
        return false;
    }

    /* Get stream info */
    ret = avformat_find_stream_info(m_fmtCtx, nullptr);
    if (ret < 0) {
        avformat_close_input(&m_fmtCtx);
        return false;
    }

    /* Find audio stream */
    m_audioStreamIdx = -1;
    for (unsigned i = 0; i < m_fmtCtx->nb_streams; i++) {
        if (m_fmtCtx->streams[i]->codecpar->codec_type == AVMEDIA_TYPE_AUDIO) {
            m_audioStreamIdx = i;
            break;
        }
    }

    if (m_audioStreamIdx < 0) {
        avformat_close_input(&m_fmtCtx);
        return false;
    }

    AVStream* audioStream = m_fmtCtx->streams[m_audioStreamIdx];
    AVCodecParameters* codecPar = audioStream->codecpar;

    /* Find decoder */
    const AVCodec* codec = avcodec_find_decoder(codecPar->codec_id);
    if (!codec) {
        avformat_close_input(&m_fmtCtx);
        return false;
    }

    /* Create codec context */
    m_codecCtx = avcodec_alloc_context3(codec);
    if (!m_codecCtx) {
        avformat_close_input(&m_fmtCtx);
        return false;
    }

    ret = avcodec_parameters_to_context(m_codecCtx, codecPar);
    if (ret < 0) {
        avcodec_free_context(&m_codecCtx);
        avformat_close_input(&m_fmtCtx);
        return false;
    }

    ret = avcodec_open2(m_codecCtx, codec, nullptr);
    if (ret < 0) {
        avcodec_free_context(&m_codecCtx);
        avformat_close_input(&m_fmtCtx);
        return false;
    }

    /* Get audio info */
    m_channels = m_codecCtx->channels;
    m_sampleRate = m_codecCtx->sample_rate;

    if (audioStream->duration != AV_NOPTS_VALUE) {
        m_duration = static_cast<double>(audioStream->duration) * 
                     av_q2d(audioStream->time_base);
        m_totalFrames = static_cast<uint64_t>(m_duration * m_sampleRate);
    } else if (m_fmtCtx->duration != AV_NOPTS_VALUE) {
        m_duration = static_cast<double>(m_fmtCtx->duration) / AV_TIME_BASE;
        m_totalFrames = static_cast<uint64_t>(m_duration * m_sampleRate);
    }

    /* Initialize resampler to convert to float interleaved */
    if (!initResampler()) {
        close();
        return false;
    }

    m_isOpen = true;
    return true;
}

bool FFmpegDecoder::initResampler() {
    m_swrCtx = swr_alloc();
    if (!m_swrCtx) return false;

    /* Set output format: interleaved float */
    av_opt_set_int(m_swrCtx, "out_channel_layout", 
                   m_channels == 2 ? AV_CH_LAYOUT_STEREO : AV_CH_LAYOUT_MONO, 0);
    av_opt_set_int(m_swrCtx, "out_sample_fmt", AV_SAMPLE_FMT_FLT, 0);
    av_opt_set_int(m_swrCtx, "out_sample_rate", m_sampleRate, 0);

    /* Set input format from codec */
    av_opt_set_int(m_swrCtx, "in_channel_layout", 
                   m_codecCtx->ch_layout.u.mask, 0);
    av_opt_set_int(m_swrCtx, "in_sample_fmt", m_codecCtx->sample_fmt, 0);
    av_opt_set_int(m_swrCtx, "in_sample_rate", m_codecCtx->sample_rate, 0);

    int ret = swr_init(m_swrCtx);
    return ret >= 0;
}

AudioInfo FFmpegDecoder::getInfo() const {
    AudioInfo info;
    info.channels = m_channels;
    info.sampleRate = m_sampleRate;
    info.totalFrames = m_totalFrames;
    info.duration = m_duration;
    info.codec = m_codecCtx ? avcodec_get_name(m_codecCtx->codec_id) : "";
    info.format = m_fmtCtx ? m_fmtCtx->iformat->name : "";
    return info;
}

int64_t FFmpegDecoder::readFrame(AudioFrame& frame, uint64_t requestFrames) {
    std::lock_guard<std::mutex> lock(m_mutex);

    if (!m_isOpen) return -1;

    frame.channels = m_channels;
    frame.sampleRate = m_sampleRate;
    frame.samples.clear();

    uint64_t totalRead = 0;
    uint64_t targetSamples = requestFrames * m_channels;

    while (totalRead < targetSamples) {
        /* Read packet */
        int ret = av_read_frame(m_fmtCtx, m_packet);
        if (ret < 0) {
            /* EOF or error */
            if (ret == AVERROR_EOF) {
                /* Flush decoder */
                m_packet->data = nullptr;
                m_packet->size = 0;
                decodePacket(m_packet);
            }
            break;
        }

        if (m_packet->stream_index == m_audioStreamIdx) {
            int decoded = decodePacket(m_packet);
            if (decoded > 0) {
                totalRead += decoded;
            }
        }

        av_packet_unref(m_packet);
    }

    frame.frameCount = totalRead / m_channels;
    frame.samples = m_tempBuffer;
    m_tempBuffer.clear();

    /* Update timestamp */
    if (m_fmtCtx && m_audioStreamIdx >= 0) {
        AVStream* stream = m_fmtCtx->streams[m_audioStreamIdx];
        frame.timestamp = static_cast<double>(m_frame->pts) * av_q2d(stream->time_base);
    }

    return static_cast<int64_t>(frame.frameCount);
}

int FFmpegDecoder::decodePacket(AVPacket* packet) {
    int ret = avcodec_send_packet(m_codecCtx, packet);
    if (ret < 0) return 0;

    while (true) {
        ret = avcodec_receive_frame(m_codecCtx, m_frame);
        if (ret == AVERROR(EAGAIN) || ret == AVERROR_EOF) {
            break;
        }
        if (ret < 0) return 0;

        /* Resample to float interleaved */
        uint8_t* output = nullptr;
        int outSamples = swr_convert(m_swrCtx, &output, m_frame->nb_samples,
                                     m_frame->data, m_frame->nb_samples);

        if (outSamples > 0) {
            float* outData = reinterpret_cast<float*>(output);
            size_t offset = m_tempBuffer.size();
            m_tempBuffer.resize(offset + outSamples * m_channels);
            memcpy(m_tempBuffer.data() + offset, outData, outSamples * m_channels * sizeof(float));
            av_freep(&output);
        }
    }

    return static_cast<int>(m_tempBuffer.size() / m_channels);
}

bool FFmpegDecoder::seek(double seconds) {
    std::lock_guard<std::mutex> lock(m_mutex);

    if (!m_isOpen || m_audioStreamIdx < 0) return false;

    AVStream* stream = m_fmtCtx->streams[m_audioStreamIdx];
    int64_t ts = static_cast<int64_t>(seconds / av_q2d(stream->time_base));

    int ret = av_seek_frame(m_fmtCtx, m_audioStreamIdx, ts, AVSEEK_FLAG_BACKWARD);
    if (ret < 0) return false;

    /* Flush buffers */
    avcodec_flush_buffers(m_codecCtx);
    swr_close(m_swrCtx);
    swr_init(m_swrCtx);
    m_tempBuffer.clear();

    return true;
}

double FFmpegDecoder::tell() const {
    if (!m_isOpen || m_audioStreamIdx < 0) return -1;

    AVStream* stream = m_fmtCtx->streams[m_audioStreamIdx];
    return static_cast<double>(m_frame->pts) * av_q2d(stream->time_base);
}

void FFmpegDecoder::close() {
    std::lock_guard<std::mutex> lock(m_mutex);

    if (m_swrCtx) {
        swr_free(&m_swrCtx);
        m_swrCtx = nullptr;
    }

    if (m_codecCtx) {
        avcodec_free_context(&m_codecCtx);
        m_codecCtx = nullptr;
    }

    if (m_fmtCtx) {
        avformat_close_input(&m_fmtCtx);
        m_fmtCtx = nullptr;
    }

    m_audioStreamIdx = -1;
    m_isOpen = false;
    m_tempBuffer.clear();
}

} // namespace arch

#endif // USE_FFMPEG_FALLBACK