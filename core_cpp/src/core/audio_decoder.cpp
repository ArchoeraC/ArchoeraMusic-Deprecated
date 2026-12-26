#include "core/audio_decoder.h"

#ifdef USE_FFMPEG

extern "C" {
#include <libavformat/avformat.h>
#include <libavcodec/avcodec.h>
#include <libavutil/avutil.h>
#include <libswresample/swresample.h>
}

namespace arch {

class FFmpegAudioDecoder : public AudioDecoder {
public:
    FFmpegAudioDecoder();
    ~FFmpegAudioDecoder() override;

    bool open(const std::string& path) override;
    void close() override;

    AudioFormat getFormat() const override;
    int64_t getDuration() const override;

    bool decodeFrame(AudioFrame& frame) override;
    bool seek(int64_t timestamp) override;

private:
    AVFormatContext* formatContext_;
    AVCodecContext* codecContext_;
    int audioStreamIndex_;
    SwrContext* swrContext_;
    AudioFormat format_;
    bool isOpened_;

    bool findAudioStream();
    bool setupResampler();
};

// Factory implementation
AudioDecoder* AudioDecoder::create(const std::string& path) {
    auto decoder = new FFmpegAudioDecoder();
    if (decoder->open(path)) {
        return decoder;
    }
    delete decoder;
    return nullptr;
}

FFmpegAudioDecoder::FFmpegAudioDecoder()
    : formatContext_(nullptr)
    , codecContext_(nullptr)
    , audioStreamIndex_(-1)
    , swrContext_(nullptr)
    , isOpened_(false)
{
    // Initialize format to zeros
    format_.sampleRate = 0;
    format_.channels = 0;
    format_.bitsPerSample = 16;  // Default to 16-bit output
    format_.codec = "unknown";
}

FFmpegAudioDecoder::~FFmpegAudioDecoder() {
    close();
}

bool FFmpegAudioDecoder::open(const std::string& path) {
    if (isOpened_) {
        close();
    }

    // Open input file
    if (avformat_open_input(&formatContext_, path.c_str(), nullptr, nullptr) != 0) {
        return false;
    }

    // Get stream info
    if (avformat_find_stream_info(formatContext_, nullptr) < 0) {
        avformat_close_input(&formatContext_);
        return false;
    }

    // Find audio stream
    if (!findAudioStream()) {
        avformat_close_input(&formatContext_);
        return false;
    }

    // Setup resampler for consistent output
    if (!setupResampler()) {
        avcodec_free_context(&codecContext_);
        avformat_close_input(&formatContext_);
        return false;
    }

    isOpened_ = true;
    return true;
}

void FFmpegAudioDecoder::close() {
    if (!isOpened_) {
        return;
    }

    if (swrContext_) {
        swr_free(&swrContext_);
        swrContext_ = nullptr;
    }

    if (codecContext_) {
        avcodec_free_context(&codecContext_);
        codecContext_ = nullptr;
    }

    if (formatContext_) {
        avformat_close_input(&formatContext_);
        formatContext_ = nullptr;
    }

    audioStreamIndex_ = -1;
    isOpened_ = false;
}

AudioFormat FFmpegAudioDecoder::getFormat() const {
    return format_;
}

int64_t FFmpegAudioDecoder::getDuration() const {
    if (!isOpened_ || !formatContext_) {
        return 0;
    }
    
    // Return duration in milliseconds
    return static_cast<int64_t>(formatContext_->duration / 1000);
}

bool FFmpegAudioDecoder::decodeFrame(AudioFrame& frame) {
    if (!isOpened_ || !codecContext_) {
        return false;
    }

    AVPacket* packet = av_packet_alloc();
    AVFrame* decodedFrame = av_frame_alloc();
    
    if (!packet || !decodedFrame) {
        av_packet_free(&packet);
        av_frame_free(&decodedFrame);
        return false;
    }

    bool success = false;
    
    while (true) {
        int ret = av_read_frame(formatContext_, packet);
        
        if (ret == AVERROR(EAGAIN)) {
            continue;
        }
        
        if (ret < 0) {
            break;  // End of file or error
        }
        
        if (packet->stream_index != audioStreamIndex_) {
            av_packet_unref(packet);
            continue;
        }

        // Send packet to decoder
        ret = avcodec_send_packet(codecContext_, packet);
        av_packet_unref(packet);
        
        if (ret == 0) {
            // Receive decoded frame
            ret = avcodec_receive_frame(codecContext_, decodedFrame);
            
            if (ret == 0) {
                // Convert frame to desired output format
                int outSamples = swr_get_out_samples(swrContext_, decodedFrame->nb_samples);
                if (outSamples <= 0) {
                    outSamples = decodedFrame->nb_samples;
                }
                
                frame.data.resize(outSamples * format_.channels);
                uint8_t* outData = reinterpret_cast<uint8_t*>(frame.data.data());
                
                int converted = swr_convert(
                    swrContext_,
                    &outData,
                    outSamples,
                    const_cast<const uint8_t**>(decodedFrame->data),
                    decodedFrame->nb_samples
                );
                
                if (converted > 0) {
                    frame.sampleCount = converted;
                    frame.timestamp = static_cast<int64_t>(
                        decodedFrame->pts * av_q2d(codecContext_->time_base) * 1000
                    );
                    success = true;
                }
                
                break;  // Successfully decoded a frame
            } else if (ret != AVERROR(EAGAIN)) {
                break;  // Error
            }
        } else if (ret != AVERROR(EAGAIN)) {
            break;  // Error
        }
    }

    av_frame_free(&decodedFrame);
    av_packet_free(&packet);
    
    return success;
}

bool FFmpegAudioDecoder::seek(int64_t timestampMs) {
    if (!isOpened_ || !formatContext_ || audioStreamIndex_ < 0) {
        return false;
    }
    
    // Convert milliseconds to AVStream time base
    AVRational timeBase = formatContext_->streams[audioStreamIndex_]->time_base;
    int64_t timestamp = av_rescale_q(
        timestampMs * 1000,  // microseconds
        {1, 1000000},
        timeBase
    );
    
    // Seek to position
    int flags = AVSEEK_FLAG_BACKWARD;
    if (av_seek_frame(formatContext_, audioStreamIndex_, timestamp, flags) < 0) {
        return false;
    }
    
    // Flush codec buffers after seek
    if (codecContext_) {
        avcodec_flush_buffers(codecContext_);
    }
    
    return true;
}

bool FFmpegAudioDecoder::findAudioStream() {
    for (unsigned i = 0; i < formatContext_->nb_streams; i++) {
        if (formatContext_->streams[i]->codecpar->codec_type == AVMEDIA_TYPE_AUDIO) {
            audioStreamIndex_ = i;
            
            // Find decoder
            const AVCodec* codec = avcodec_find_decoder(
                formatContext_->streams[i]->codecpar->codec_id
            );
            
            if (!codec) {
                continue;
            }
            
            // Allocate codec context
            codecContext_ = avcodec_alloc_context3(codec);
            if (!codecContext_) {
                continue;
            }
            
            // Copy codec parameters
            if (avcodec_parameters_to_context(
                codecContext_,
                formatContext_->streams[i]->codecpar
            ) < 0) {
                avcodec_free_context(&codecContext_);
                continue;
            }
            
            // Open codec
            if (avcodec_open2(codecContext_, codec, nullptr) < 0) {
                avcodec_free_context(&codecContext_);
                continue;
            }
            
            // Set format information
            format_.sampleRate = codecContext_->sample_rate;
            format_.channels = codecContext_->channels;
            format_.bitsPerSample = 16;
            format_.codec = codec->name ? codec->name : "unknown";
            
            return true;
        }
    }
    
    return false;
}

bool FFmpegAudioDecoder::setupResampler() {
    if (!codecContext_) {
        return false;
    }
    
    // Setup resampler: convert any format to S16 interleaved
    swrContext_ = swr_alloc_set_opts(
        nullptr,
        AV_CH_LAYOUT_STEREO,          // Output channel layout
        AV_SAMPLE_FMT_S16,             // Output sample format (16-bit signed)
        codecContext_->sample_rate,     // Output sample rate
        codecContext_->channel_layout,  // Input channel layout
        codecContext_->sample_fmt,      // Input sample format
        codecContext_->sample_rate,     // Input sample rate
        0,
        nullptr
    );
    
    if (!swrContext_) {
        return false;
    }
    
    if (swr_init(swrContext_) < 0) {
        swr_free(&swrContext_);
        return false;
    }
    
    return true;
}

} // namespace arch

#endif // USE_FFMPEG
