/*
 * AudioCore.h - 非FFmpeg音频处理框架核心接口
 * 
 * 特性:
 * - 支持格式: MP3 (minimp3), FLAC (dr_flac), WAV (dr_wav)
 * - 双模式: 整段解码 + 流式解码
 * - 精确Seek (带比特储备热身)
 * - DSP效果链 (增益/淡入淡出/限幅器)
 * - 无锁环形缓冲区 (解码线程 <-> 播放线程)
 * - 跨平台音频输出 (WASAPI/CoreAudio/PulseAudio+ALSA)
 *
 * 许可证: MIT
 * 依赖库: minimp3 (CC0), dr_flac/dr_wav (Public Domain)
 */

#ifndef AUDIOCORE_H
#define AUDIOCORE_H

#include <stdint.h>
#include <stddef.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/* ======================== 错误码 ======================== */
typedef enum {
    AUDIO_OK = 0,
    AUDIO_ERR_UNKNOWN = -1,
    AUDIO_ERR_INVALID_PARAM = -2,
    AUDIO_ERR_NOT_FOUND = -3,        /* 文件不存在 */
    AUDIO_ERR_UNSUPPORTED = -4,      /* 不支持的格式 */
    AUDIO_ERR_DECODE = -5,           /* 解码失败 */
    AUDIO_ERR_SEEK = -6,             /* Seek失败 */
    AUDIO_ERR_NO_MEMORY = -7,        /* 内存不足 */
    AUDIO_ERR_DEVICE = -8,           /* 音频设备错误 */
    AUDIO_ERR_EOF = -9               /* 到达文件末尾 */
} AudioError;

/* ======================== 音频格式 ======================== */
typedef enum {
    AUDIO_FMT_UNKNOWN = 0,
    AUDIO_FMT_MP3,
    AUDIO_FMT_FLAC,
    AUDIO_FMT_WAV
} AudioFormat;

/* ======================== 音频信息 ======================== */
typedef struct {
    uint32_t channels;       /* 声道数 (1=单声道, 2=立体声) */
    uint32_t sample_rate;    /* 采样率 (Hz), 如 44100, 48000 */
    uint64_t total_frames;   /* 总帧数 (每声道样本数), 流式时可能为0 */
    double   duration;       /* 时长(秒) */
} AudioInfo;

/* ======================== PCM缓冲区 ======================== */
typedef struct {
    float*    samples;       /* 交错存储PCM数据 [-1.0, 1.0], 布局: [L,R,L,R,...] */
    uint64_t  frame_count;   /* 帧数 (每声道样本数) */
    uint32_t  channels;
    uint32_t  sample_rate;
} AudioBuffer;

/* ======================== 解码器接口 ======================== */

/* 解码器不透明句柄 */
typedef struct AudioDecoder AudioDecoder;

/**
 * 打开音频文件进行解码
 * @param path 文件路径
 * @param out_decoder 输出解码器指针
 * @return AUDIO_OK成功, 其他值错误
 */
AudioError audio_decoder_open(const char* path, AudioDecoder** out_decoder);

/**
 * 获取音频信息
 * @param dec 解码器
 * @param info 输出信息
 */
void audio_decoder_get_info(const AudioDecoder* dec, AudioInfo* info);

/**
 * 流式读取PCM数据 (拉取模型)
 * @param dec 解码器
 * @param buffer 输出缓冲区 (需至少容纳 frame_count * channels 个float)
 * @param frame_count 请求的帧数
 * @return 实际读取的帧数, 0表示EOF或错误
 */
uint64_t audio_decoder_read(AudioDecoder* dec, float* buffer, uint64_t frame_count);

/**
 * 精确Seek到指定帧位置
 * MP3会自动向前多解若干帧做比特储备热身
 * @param dec 解码器
 * @param frame 目标帧位置 (每声道)
 * @return AUDIO_OK成功
 */
AudioError audio_decoder_seek(AudioDecoder* dec, uint64_t frame);

/**
 * 获取当前位置 (帧)
 */
uint64_t audio_decoder_tell(const AudioDecoder* dec);

/**
 * 关闭解码器并释放资源
 */
void audio_decoder_close(AudioDecoder* dec);

/* ======================== 整段解码辅助函数 ======================== */

/**
 * 将整个文件解码到AudioBuffer (适合短文件或需要全部数据的场景)
 * 注意: 大文件可能占用大量内存, 建议用流式接口
 * @param path 文件路径
 * @param buffer 输出的缓冲区, 需调用 audio_buffer_free 释放
 * @return AUDIO_OK成功
 */
AudioError audio_decode_file(const char* path, AudioBuffer* buffer);

/**
 * 释放AudioBuffer内存
 */
void audio_buffer_free(AudioBuffer* buffer);

/**
 * 克隆AudioBuffer
 */
AudioError audio_buffer_clone(const AudioBuffer* src, AudioBuffer* dst);


/* ======================== DSP效果接口 ======================== */

/* 效果不透明句柄 */
typedef struct AudioEffect AudioEffect;

/* 增益效果 */
AudioError audio_effect_gain_create(double gain_db, AudioEffect** out_effect);
void audio_effect_gain_set(AudioEffect* effect, double gain_db);  /* 实时可调 */

/* 淡入效果 */
AudioError audio_effect_fade_in_create(uint32_t sample_rate, double duration_sec, AudioEffect** out_effect);

/* 淡出效果 */
AudioError audio_effect_fade_out_create(uint32_t sample_rate, double duration_sec, AudioEffect** out_effect);

/* 限幅器 (防止削波) */
AudioError audio_effect_limiter_create(AudioEffect** out_effect);

/* 归一化 (整段处理, 非流式安全) */
AudioError audio_buffer_normalize(AudioBuffer* buffer, double target_db);

/**
 * 处理一块PCM数据 (原地修改)
 * @param effect 效果
 * @param buffer PCM数据
 * @param frames 帧数
 * @param channels 声道数
 * @param sample_rate 采样率
 */
void audio_effect_process(AudioEffect* effect, float* buffer, 
                          uint64_t frames, uint32_t channels, uint32_t sample_rate);

/**
 * 重置效果内部状态 (seek后必须调用)
 */
void audio_effect_reset(AudioEffect* effect);

void audio_effect_close(AudioEffect* effect);


/* ======================== 效果链 ======================== */

typedef struct EffectChain EffectChain;

AudioError audio_chain_create(EffectChain** out_chain);
void audio_chain_add(EffectChain* chain, AudioEffect* effect);
void audio_chain_process(EffectChain* chain, float* buffer, 
                         uint64_t frames, uint32_t channels, uint32_t sample_rate);
void audio_chain_reset(EffectChain* chain);  /* seek后重置所有效果 */
void audio_chain_close(EffectChain* chain);


/* ======================== 环形缓冲区 ======================== */

typedef struct RingBuffer RingBuffer;

/**
 * 创建环形缓冲区
 * @param capacity 容量 (float个数, 建议 = sampleRate * channels * 缓冲秒数)
 */
AudioError ring_buffer_create(size_t capacity, RingBuffer** out_buf);

/* 写入数据 (生产者/解码线程调用) */
size_t ring_buffer_write(RingBuffer* buf, const float* data, size_t count);

/* 读取数据 (消费者/播放回调线程调用) */
size_t ring_buffer_read(RingBuffer* buf, float* data, size_t count);

/* 当前可读数据量 */
size_t ring_buffer_available(const RingBuffer* buf);

/* 清空缓冲区 (seek时使用) */
void ring_buffer_clear(RingBuffer* buf);

void ring_buffer_close(RingBuffer* buf);


/* ======================== 流式播放管线 ======================== */

typedef struct StreamPipeline StreamPipeline;

/**
 * 创建流式播放管线
 * @param dec 已打开的解码器 (管线接管所有权)
 * @param chain 效果链 (可为NULL)
 * @param block_frames 每次解码块大小 (建议4096-8192)
 * @param ring_sec 环形缓冲秒数 (建议1.0-3.0)
 */
AudioError pipeline_create(AudioDecoder* dec, EffectChain* chain,
                           uint64_t block_frames, double ring_sec,
                           StreamPipeline** out_pipe);

/**
 * 获取管线输出的音频信息
 */
const AudioInfo* pipeline_get_info(const StreamPipeline* pipe);

/**
 * 泵送: 解码线程循环调用此函数填充环形缓冲
 * @return true表示还有数据可泵, false表示已结束
 */
bool pipeline_pump(StreamPipeline* pipe);

/**
 * 拉取: 播放回调线程调用此函数获取PCM数据
 * @param buffer 输出缓冲区
 * @param frame_count 请求帧数
 * @return 实际返回的帧数
 */
uint64_t pipeline_pull(StreamPipeline* pipe, float* buffer, uint64_t frame_count);

/**
 * Seek: 先停泵->清缓冲->seek解码器->重启
 */
AudioError pipeline_seek(StreamPipeline* pipe, uint64_t frame);

/** 是否已结束 (EOF且缓冲为空) */
bool pipeline_finished(const StreamPipeline* pipe);

void pipeline_close(StreamPipeline* pipe);


/* ======================== 音频输出接口 ======================== */

typedef struct AudioOutput AudioOutput;

/**
 * 回调类型: 填充PCM数据
 * @param user_data 用户上下文
 * @param buffer 输出缓冲区
 * @param frame_count 需要的帧数
 * @return 实际填充的帧数
 */
typedef uint64_t (*AudioFillCallback)(void* user_data, float* buffer, uint64_t frame_count);

/**
 * 初始化音频输出设备
 * @param sample_rate 期望采样率
 * @param channels 声道数
 * @return 实际使用的采样率 (设备可能不同, 需据此配置重采样)
 */
AudioError audio_output_create(uint32_t sample_rate, uint32_t channels, AudioOutput** out_output);

/**
 * 开始播放 (传入fill回调)
 */
AudioError audio_output_start(AudioOutput* output, AudioFillCallback callback, void* user_data);

/**
 * 停止播放
 */
void audio_output_stop(AudioOutput* output);

/**
 * 获取设备实际采样率 (可能与请求的不同)
 */
uint32_t audio_output_get_sample_rate(const AudioOutput* output);

/**
 * 获取声道数
 */
uint32_t audio_output_get_channels(const AudioOutput* output);

void audio_output_close(AudioOutput* output);

/**
 * 获取平台默认音频输出描述字符串 (用于调试)
 */
const char* audio_output_backend_name(void);

#ifdef __cplusplus
}
#endif

#endif /* AUDIOCORE_H */
