/*
 * audio_core.cpp - 非FFmpeg音频处理框架实现
 *
 * 依赖 (需放在 include/third_party/ 目录下):
 *   minimp3_ex.h   https://github.com/lieff/minimp3   (CC0/Public Domain)
 *   dr_flac.h      https://github.com/mackron/dr_libs    (Public Domain)
 *   dr_wav.h       https://github.com/mackron/dr_libs
 */

#include "audio_core.h"
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <math.h>
#include <atomic>

/* ======================== 引入第三方单头文件库 ======================== */
#define MINIMP3_IMPLEMENTATION
#define MINIMP3_FLOAT_OUTPUT
#include "third_party/minimp3_ex.h"

#define DR_FLAC_IMPLEMENTATION
#include "third_party/dr_flac.h"

#define DR_WAV_IMPLEMENTATION
#include "third_party/dr_wav.h"

/* ======================== 内部辅助宏 ======================== */
#define AUDIO_MAX(a, b) ((a) > (b) ? (a) : (b))
#define AUDIO_MIN(a, b) ((a) < (b) ? (a) : (b))

#ifdef _WIN32
    #define AUDIO_THREAD_LOCAL __declspec(thread)
#else
    #define AUDIO_THREAD_LOCAL __thread
#endif

/* ================================================================
 *                        格式嗅探
 * ================================================================ */

static AudioFormat detect_format_by_header(const char* path)
{
    FILE* f = fopen(path, "rb");
    if (!f) return AUDIO_FMT_UNKNOWN;

    unsigned char header[12] = {0};
    size_t n = fread(header, 1, 12, f);
    fclose(f);

    if (n < 4) return AUDIO_FMT_UNKNOWN;

    /* RIFF....WAVE */
    if (header[0] == 'R' && header[1] == 'I' && 
        header[2] == 'F' && header[3] == 'F')
        return AUDIO_FMT_WAV;

    /* fLaC */
    if (header[0] == 'f' && header[1] == 'L' &&
        header[2] == 'a' && header[3] == 'C')
        return AUDIO_FMT_FLAC;

    /* ID3 tag -> MP3 */
    if (header[0] == 'I' && header[1] == 'D' &&
        header[2] == '3')
        return AUDIO_FMT_MP3;

    /* MPEG frame sync: 0xFFEx */
    if (header[0] == 0xFF && (header[1] & 0xE0) == 0xE0)
        return AUDIO_FMT_MP3;

    return AUDIO_FMT_UNKNOWN;
}

static AudioFormat detect_format_by_ext(const char* path)
{
    const char* dot = strrchr(path, '.');
    if (!dot) return AUDIO_FMT_UNKNOWN;
    
    char ext[8] = {0};
    for (int i = 0; i < 7 && dot[i + 1]; i++) {
        unsigned char c = (unsigned char)dot[i + 1];
        ext[i] = (c >= 'A' && c <= 'Z') ? (char)(c + 32) : (char)c;
    }

    if (strcmp(ext, "mp3") == 0) return AUDIO_FMT_MP3;
    if (strcmp(ext, "flac") == 0) return AUDIO_FMT_FLAC;
    if (strcmp(ext, "wav") == 0 || strcmp(ext, "wave") == 0) return AUDIO_FMT_WAV;
    
    return AUDIO_FMT_UNKNOWN;
}


/* ================================================================
 *                      解码器基类与实现
 * ================================================================ */

struct AudioDecoder {
    /* 公共信息 */
    AudioInfo info;
    
    /* 虚函数表: 根据格式不同使用不同的实现 */
    enum { DECODER_MP3, DECODER_FLAC, DECODER_WAV } type;
    
    /* 当前读取位置 (帧) */
    std::atomic<uint64_t> position;
    
    union {
        mp3dec_ex_t mp3;     /* MP3解码器状态 */
        
        struct {
            drflac* flac;    /* FLAC解码器指针 (堆分配) */
            bool owns_flac;  /* 是否拥有flac指针 */
        } flac_ctx;
        
        drwav wav;           /* WAV解码器状态 */
    };
};

/* ---------- WAV 解码器 ---------- */

static AudioError wav_decoder_open(AudioDecoder* dec, const char* path)
{
    dec->type = AudioDecoder::DECODER_WAV;
    
    if (!drwav_init_file(&dec->wav, path, NULL)) {
        return AUDIO_ERR_DECODE;
    }

    dec->info.channels     = dec->wav.channels;
    dec->info.sample_rate  = dec->wav.sampleRate;
    dec->info.total_frames = (uint64_t)dec->wav.totalPCMFrameCount;
    dec->info.duration     = (double)dec->info.total_frames / dec->info.sample_rate;
    
    dec->position.store(0);
    return AUDIO_OK;
}

static uint64_t wav_decoder_read(AudioDecoder* dec, float* buffer, uint64_t frames)
{
    uint64_t read = drwav_read_pcm_frames_f32(&dec->wav, frames, buffer);
    dec->position.fetch_add(read);
    return read;
}

static AudioError wav_decoder_seek(AudioDecoder* dec, uint64_t target_frame)
{
    if (drwav_seek_to_pcm_frame(&dec->wav, (drwav_uint64)target_frame)) {
        dec->position.store(target_frame);
        return AUDIO_OK;
    }
    return AUDIO_ERR_SEEK;
}

static void wav_decoder_close(AudioDecoder* dec)
{
    drwav_uninit(&dec->wav);
}

/* ---------- FLAC 解码器 ---------- */

static AudioError flac_decoder_open(AudioDecoder* dec, const char* path)
{
    dec->type = AudioDecoder::DECODER_FLAC;
    
    drflac* flac = drflac_open_file(path, NULL);
    if (!flac) {
        return AUDIO_ERR_DECODE;
    }

    dec->flac_ctx.flac      = flac;
    dec->flac_ctx.owns_flac  = true;

    dec->info.channels     = flac->channels;
    dec->info.sample_rate  = flac->sampleRate;
    dec->info.total_frames = (uint64_t)flac->totalPCMFrameCount;
    dec->info.duration     = (double)dec->info.total_frames / dec->info.sample_rate;

    dec->position.store(0);
    return AUDIO_OK;
}

static uint64_t flac_decoder_read(AudioDecoder* dec, float* buffer, uint64_t frames)
{
    uint64_t read = drflac_read_pcm_frames_f32(dec->flac_ctx.flac, frames, buffer);
    dec->position.fetch_add(read);
    return read;
}

static AudioError flac_decoder_seek(AudioDecoder* dec, uint64_t target_frame)
{
    if (drflac_seek_to_pcm_frame(dec->flac_ctx.flac, (drflac_uint64)target_frame)) {
        dec->position.store(target_frame);
        return AUDIO_OK;
    }
    return AUDIO_ERR_SEEK;
}

static void flac_decoder_close(AudioDecoder* dec)
{
    if (dec->flac_ctx.flac && dec->flac_ctx.owns_flac) {
        drflac_close(dec->flac_ctx.flac);
        dec->flac_ctx.flac = NULL;
    }
}

/* ---------- MP3 解码器 (含精确seek + 比特储备热身) ---------- */

/*
 * MP3精确Seek说明:
 * MP3帧不是完全独立的, 因为有比特储备(bit reservoir)机制.
 * 一帧的数据可能引用前面几帧的比特.
 * 所以直接跳到目标帧后, 头几十毫秒的输出可能是错的.
 * 
 * 解决方案: seek时向前多解约2个MP3帧(1152样本*2=2304),
 * 让解码器内部状态收敛到正确值后再从目标位置开始输出.
 */
static const uint64_t MP3_WARMUP_FRAMES = 2304; /* 约2个MP3帧用于热身 */

static AudioError mp3_decoder_open(AudioDecoder* dec, const char* path)
{
    dec->type = AudioDecoder::DECODER_MP3;

    if (mp3dec_ex_open(&dec->mp3, path, MP3D_SEEK_TO_SAMPLE) != 0) {
        return AUDIO_ERR_DECODE;
    }

    dec->info.channels     = dec->mp3.info.channels;
    dec->info.sample_rate  = dec->mp3.info.hz;
    
    uint64_t total_samples = (uint64_t)dec->mp3.samples;
    dec->info.total_frames = dec->info.channels > 0 
                             ? total_samples / dec->info.channels 
                             : 0;
    dec->info.duration     = dec->info.sample_rate > 0 
                             ? (double)total_samples / (dec->info.sample_rate * dec->info.channels)
                             : 0.0;

    dec->position.store(0);
    return AUDIO_OK;
}

static uint64_t mp3_decoder_read(AudioDecoder* dec, float* buffer, uint64_t frames)
{
    size_t want = (size_t)(frames * dec->info.channels);
    size_t got  = mp3dec_ex_read(&dec->mp3, buffer, want);
    
    uint64_t read_frames = dec->info.channels > 0 ? got / dec->info.channels : 0;
    dec->position.fetch_add(read_frames);
    return read_frames;
}

/*
 * 精确seek实现:
 * 1. 计算热身起始位置 (目标位置 - WARMUP_FRAMES)
 * 2. seek到热身起始位置
 * 3. 解码并丢弃 [warmup_start, target) 区间的数据
 * 4. 之后read就从正确位置开始输出
 */
static AudioError mp3_decoder_seek(AudioDecoder* dec, uint64_t target_frame)
{
    if (target_frame >= dec->info.total_frames && dec->info.total_frames > 0) {
        target_frame = dec->info.total_frames - 1;
    }

    /* 计算热身起始位置 (以交错样本计) */
    uint64_t warmup_start = 0;
    if (target_frame > MP3_WARMUP_FRAMES) {
        warmup_start = target_frame - MP3_WARMUP_FRAMES;
    }

    /* seek到热身起始位置 */
    uint64_t sample_pos = warmup_start * dec->info.channels;
    int ret = mp3dec_ex_seek(&dec->mp3, sample_pos);
    if (ret != 0) {
        return AUDIO_ERR_SEEK;
    }

    /* 解码并丢弃热身区间, 让解码器状态收敛 */
    uint64_t discard_count = (target_frame - warmup_start) * dec->info.channels;
    if (discard_count > 0) {
        float* temp_buf = (float*)malloc((size_t)AUDIO_MIN(discard_count, 65536) * sizeof(float));
        if (temp_buf) {
            uint64_t left = discard_count;
            while (left > 0) {
                size_t chunk = (size_t)AUDIO_MIN(left, 65536);
                size_t got = mp3dec_ex_read(&dec->mp3, temp_buf, chunk);
                if (got == 0) break; /* 到达EOF */
                left -= got;
            }
            free(temp_buf);
        }
    }

    dec->position.store(target_frame);
    return AUDIO_OK;
}

static void mp3_decoder_close(AudioDecoder* dec)
{
    mp3dec_ex_close(&dec->mp3);
}


/* ================================================================
 *                      公共API实现 - 解码器
 * ================================================================ */

AudioError audio_decoder_open(const char* path, AudioDecoder** out_decoder)
{
    if (!path || !out_decoder) return AUDIO_ERR_INVALID_PARAM;

    *out_decoder = NULL;

    /* 先尝试按文件头嗅探 */
    AudioFormat fmt = detect_format_by_header(path);
    
    /* 嗢探失败则尝试扩展名 */
    if (fmt == AUDIO_FMT_UNKNOWN) {
        fmt = detect_format_by_ext(path);
    }
    if (fmt == AUDIO_FMT_UNKNOWN) {
        return AUDIO_ERR_UNSUPPORTED;
    }

    AudioDecoder* dec = (AudioDecoder*)calloc(1, sizeof(AudioDecoder));
    if (!dec) return AUDIO_ERR_NO_MEMORY;

    AudioError err = AUDIO_OK;
    switch (fmt) {
        case AUDIO_FMT_WAV:
            err = wav_decoder_open(dec, path);
            break;
        case AUDIO_FMT_FLAC:
            err = flac_decoder_open(dec, path);
            break;
        case AUDIO_FMT_MP3:
            err = mp3_decoder_open(dec, path);
            break;
        default:
            free(dec);
            return AUDIO_ERR_UNSUPPORTED;
    }

    if (err != AUDIO_OK) {
        free(dec);
        return err;
    }

    *out_decoder = dec;
    return AUDIO_OK;
}

void audio_decoder_get_info(const AudioDecoder* dec, AudioInfo* info)
{
    if (dec && info) {
        memcpy(info, &dec->info, sizeof(AudioInfo));
    }
}

uint64_t audio_decoder_read(AudioDecoder* dec, float* buffer, uint64_t frame_count)
{
    if (!dec || !buffer || frame_count == 0) return 0;

    switch (dec->type) {
        case AudioDecoder::DECODER_WAV:  return wav_decoder_read(dec, buffer, frame_count);
        case AudioDecoder::DECODER_FLAC: return flac_decoder_read(dec, buffer, frame_count);
        case AudioDecoder::DECODER_MP3:  return mp3_decoder_read(dec, buffer, frame_count);
        default: return 0;
    }
}

AudioError audio_decoder_seek(AudioDecoder* dec, uint64_t frame)
{
    if (!dec) return AUDIO_ERR_INVALID_PARAM;

    switch (dec->type) {
        case AudioDecoder::DECODER_WAV:  return wav_decoder_seek(dec, frame);
        case AudioDecoder::DECODER_FLAC: return flac_decoder_seek(dec, frame);
        case AudioDecoder::DECODER_MP3:  return mp3_decoder_seek(dec, frame);
        default: return AUDIO_ERR_UNSUPPORTED;
    }
}

uint64_t audio_decoder_tell(const AudioDecoder* dec)
{
    return dec ? dec->position.load() : 0;
}

void audio_decoder_close(AudioDecoder* dec)
{
    if (!dec) return;
    
    switch (dec->type) {
        case AudioDecoder::DECODER_WAV:  wav_decoder_close(dec); break;
        case AudioDecoder::DECODER_FLAC: flac_decoder_close(dec); break;
        case AudioDecoder::DECODER_MP3:  mp3_decoder_close(dec); break;
        default: break;
    }
    
    free(dec);
}


/* ================================================================
 *                     整段解码辅助函数
 * ================================================================ */

AudioError audio_decode_file(const char* path, AudioBuffer* buffer)
{
    if (!path || !buffer) return AUDIO_ERR_INVALID_PARAM;
    memset(buffer, 0, sizeof(AudioBuffer));

    AudioDecoder* dec = NULL;
    AudioError err = audio_decoder_open(path, &dec);
    if (err != AUDIO_OK) return err;

    AudioInfo info;
    audio_decoder_get_info(dec, &info);

    if (info.total_frames == 0 || info.channels == 0) {
        audio_decoder_close(dec);
        return AUDIO_ERR_DECODE;
    }

    /* 分配完整缓冲区 */
    size_t total_samples = (size_t)(info.total_frames * info.channels);
    buffer->samples = (float*)malloc(total_samples * sizeof(float));
    if (!buffer->samples) {
        audio_decoder_close(dec);
        return AUDIO_ERR_NO_MEMORY;
    }

    /* 分块读取 (避免一次性请求过大) */
    const uint64_t CHUNK_SIZE = 8192;
    float* tmp_buf = buffer->samples;
    uint64_t total_read = 0;

    while (total_read < info.total_frames) {
        uint64_t to_read = AUDIO_MIN(CHUNK_SIZE, info.total_frames - total_read);
        uint64_t got = audio_decoder_read(dec, tmp_buf, to_read);
        if (got == 0) break;
        
        tmp_buf += got * info.channels;
        total_read += got;
    }

    buffer->frame_count = total_read;
    buffer->channels    = info.channels;
    buffer->sample_rate = info.sample_rate;

    /* 如果实际读到的少于预期, 缩小缓冲区 */
    if (total_read < info.total_frames) {
        float* shrinked = (float*)realloc(buffer->samples, 
                                          (size_t)(total_read * info.channels) * sizeof(float));
        if (shrinked) buffer->samples = shrinked;
    }

    audio_decoder_close(dec);
    return AUDIO_OK;
}

void audio_buffer_free(AudioBuffer* buffer)
{
    if (buffer && buffer->samples) {
        free(buffer->samples);
        buffer->samples = NULL;
        buffer->frame_count = 0;
    }
}

AudioError audio_buffer_clone(const AudioBuffer* src, AudioBuffer* dst)
{
    if (!src || !dst) return AUDIO_ERR_INVALID_PARAM;
    
    dst->channels    = src->channels;
    dst->sample_rate = src->sample_rate;
    dst->frame_count = src->frame_count;
    
    size_t size = (size_t)(src->frame_count * src->channels) * sizeof(float);
    dst->samples = (float*)malloc(size);
    if (!dst->samples && size > 0) return AUDIO_ERR_NO_MEMORY;
    
    if (dst->samples && src->samples) {
        memcpy(dst->samples, src->samples, size);
    }
    return AUDIO_OK;
}


/* ================================================================
 *                         DSP 效果实现
 * ================================================================ */

struct AudioEffect {
    enum {
        AudioEffect::EFFECT_GAIN,
        AudioEffect::EFFECT_FADE_IN,
        AudioEffect::EFFECT_FADE_OUT,
        AudioEffect::EFFECT_LIMITER
    } type;
    
    /* 增益效果参数 */
    struct {
        std::atomic<float> factor;
    } gain;
    
    /* 淡入淡出效果参数 */
    struct {
        uint64_t fade_frames;  /* 淡入/淡出总帧数 */
        uint64_t current_frame;/* 当前已处理帧数 */
    } fade;
};

AudioError audio_effect_gain_create(double gain_db, AudioEffect** out_effect)
{
    if (!out_effect) return AUDIO_ERR_INVALID_PARAM;
    
    AudioEffect* fx = (AudioEffect*)calloc(1, sizeof(AudioEffect));
    if (!fx) return AUDIO_ERR_NO_MEMORY;
    
    fx->type = AudioEffect::EFFECT_GAIN;
    fx->gain.factor.store((float)pow(10.0, gain_db / 20.0));
    
    *out_effect = fx;
    return AUDIO_OK;
}

void audio_effect_gain_set(AudioEffect* effect, double gain_db)
{
    if (effect && effect->type == AudioEffect::EFFECT_GAIN) {
        effect->gain.factor.store((float)pow(10.0, gain_db / 20.0));
    }
}

AudioError audio_effect_fade_in_create(uint32_t sample_rate, double duration_sec, 
                                        AudioEffect** out_effect)
{
    if (!out_effect) return AUDIO_ERR_INVALID_PARAM;
    
    AudioEffect* fx = (AudioEffect*)calloc(1, sizeof(AudioEffect));
    if (!fx) return AUDIO_ERR_NO_MEMORY;
    
    fx->type = AudioEffect::EFFECT_FADE_IN;
    fx->fade.fade_frames  = (uint64_t)(duration_sec * sample_rate);
    fx->fade.current_frame = 0;
    
    *out_effect = fx;
    return AUDIO_OK;
}

AudioError audio_effect_fade_out_create(uint32_t sample_rate, double duration_sec,
                                         AudioEffect** out_effect)
{
    if (!out_effect) return AUDIO_ERR_INVALID_PARAM;
    
    AudioEffect* fx = (AudioEffect*)calloc(1, sizeof(AudioEffect));
    if (!fx) return AUDIO_ERR_NO_MEMORY;
    
    fx->type = AudioEffect::EFFECT_FADE_OUT;
    fx->fade.fade_frames  = (uint64_t)(duration_sec * sample_rate);
    fx->fade.current_frame = 0;
    
    *out_effect = fx;
    return AUDIO_OK;
}

AudioError audio_effect_limiter_create(AudioEffect** out_effect)
{
    if (!out_effect) return AUDIO_ERR_INVALID_PARAM;
    
    AudioEffect* fx = (AudioEffect*)calloc(1, sizeof(AudioEffect));
    if (!fx) return AUDIO_ERR_NO_MEMORY;
    
    fx->type = AudioEffect::EFFECT_LIMITER;
    
    *out_effect = fx;
    return AUDIO_OK;
}

void audio_effect_process(AudioEffect* effect, float* buffer,
                          uint64_t frames, uint32_t channels, uint32_t sample_rate)
{
    if (!effect || !buffer || frames == 0 || channels == 0) return;
    
    uint64_t total = frames * channels;
    
    switch (effect->type) {
        case AudioEffect::EFFECT_GAIN:
        {
            float g = effect->gain.factor.load();
            for (uint64_t i = 0; i < total; ++i) {
                buffer[i] *= g;
            }
            break;
        }
        
        case AudioEffect::EFFECT_FADE_IN:
        {
            for (uint64_t f = 0; f < frames; ++f) {
                float g;
                if (effect->fade.current_frame < effect->fade.fade_frames) {
                    g = (float)effect->fade.current_frame / (float)effect->fade.fade_frames;
                } else {
                    g = 1.0f;
                }
                
                for (uint32_t c = 0; c < channels; ++c) {
                    buffer[f * channels + c] *= g;
                }
                
                effect->fade.current_frame++;
            }
            break;
        }
        
        case AudioEffect::EFFECT_FADE_OUT:
        {
            /* 淡出需要知道总帧数才能计算正确的包络位置.
             * 这里假设效果链在创建时已知总长度, 或由外部设置.
             * 如果不知道总长度, 从末尾倒推可能更合理.
             * 当前简化实现: 从头开始线性递减.
             * 完整版本应该支持设置总帧数或反向计数. */
            for (uint64_t f = 0; f < frames; ++f) {
                float g;
                if (effect->fade.current_frame < effect->fade.fade_frames) {
                    g = 1.0f - (float)effect->fade.current_frame / (float)effect->fade.fade_frames;
                } else {
                    g = 0.0f;
                }
                
                for (uint32_t c = 0; c < channels; ++c) {
                    buffer[f * channels + c] *= g;
                }
                
                effect->fade.current_frame++;
            }
            break;
        }
        
        case AudioEffect::EFFECT_LIMITER:
        {
            for (uint64_t i = 0; i < total; ++i) {
                if (buffer[i] > 1.0f)  buffer[i] = 1.0f;
                if (buffer[i] < -1.0f) buffer[i] = -1.0f;
            }
            break;
        }
    }
}

void audio_effect_reset(AudioEffect* effect)
{
    if (!effect) return;
    
    if (effect->type == AudioEffect::EFFECT_FADE_IN || effect->type == AudioEffect::EFFECT_FADE_OUT) {
        effect->fade.current_frame = 0;
    }
}

void audio_effect_close(AudioEffect* effect)
{
    if (effect) free(effect);
}


/* ================================================================
 *                    整段归一化 (非流式安全)
 * ================================================================ */

AudioError audio_buffer_normalize(AudioBuffer* buffer, double target_db)
{
    if (!buffer || !buffer->samples || buffer->frame_count == 0) {
        return AUDIO_ERR_INVALID_PARAM;
    }

    /* 找峰值 */
    float peak = 0.0f;
    uint64_t total = buffer->frame_count * buffer->channels;
    for (uint64_t i = 0; i < total; ++i) {
        float a = fabsf(buffer->samples[i]);
        if (a > peak) peak = a;
    }

    if (peak < 1e-9f) return AUDIO_OK; /* 静音, 无操作 */

    float target_amp = (float)pow(10.0, target_db / 20.0);
    float factor = target_amp / peak;

    for (uint64_t i = 0; i < total; ++i) {
        buffer->samples[i] *= factor;
    }

    return AUDIO_OK;
}


/* ================================================================
 *                          效果链
 * ================================================================ */

struct EffectChain {
    AudioEffect** effects;
    int count;
    int capacity;
};

AudioError audio_chain_create(EffectChain** out_chain)
{
    if (!out_chain) return AUDIO_ERR_INVALID_PARAM;
    
    EffectChain* chain = (EffectChain*)calloc(1, sizeof(EffectChain));
    if (!chain) return AUDIO_ERR_NO_MEMORY;
    
    chain->capacity = 8;
    chain->effects = (AudioEffect**)calloc(chain->capacity, sizeof(AudioEffect*));
    if (!chain->effects) {
        free(chain);
        return AUDIO_ERR_NO_MEMORY;
    }
    
    chain->count = 0;
    *out_chain = chain;
    return AUDIO_OK;
}

void audio_chain_add(EffectChain* chain, AudioEffect* effect)
{
    if (!chain || !effect) return;
    
    if (chain->count >= chain->capacity) {
        int new_cap = chain->capacity * 2;
        AudioEffect** new_arr = (AudioEffect**)realloc(chain->effects, 
                                                       new_cap * sizeof(AudioEffect*));
        if (new_arr) {
            chain->effects = new_arr;
            chain->capacity = new_cap;
        } else {
            return; /* 扩容失败, 放弃添加 */
        }
    }
    
    chain->effects[chain->count++] = effect;
}

void audio_chain_process(EffectChain* chain, float* buffer,
                         uint64_t frames, uint32_t channels, uint32_t sample_rate)
{
    if (!chain) return;
    
    for (int i = 0; i < chain->count; ++i) {
        if (chain->effects[i]) {
            audio_effect_process(chain->effects[i], buffer, frames, channels, sample_rate);
        }
    }
}

void audio_chain_reset(EffectChain* chain)
{
    if (!chain) return;
    
    for (int i = 0; i < chain->count; ++i) {
        audio_effect_reset(chain->effects[i]);
    }
}

void audio_chain_close(EffectChain* chain)
{
    if (!chain) return;
    
    /* 注意: 不释放effects, 由调用者管理生命周期 */
    free(chain->effects);
    free(chain);
}
