/*
 * audio_pipeline.cpp - 环形缓冲区 + 流式播放管线实现
 *
 * 线程模型:
 *   解码线程 (生产者): pipeline_pump() -> 解码 -> DSP处理 -> ring_buffer_write()
 *   播放回调 (消费者): pipeline_pull() -> ring_buffer_read() -> 送往音频设备
 *
 * 无锁设计: 使用原子操作, 适合实时音频场景
 */

#include "audio_core.h"
#include <stdlib.h>
#include <string.h>
#include <atomic>

/* ================================================================
 *                      无锁环形缓冲区
 * ================================================================
 *
 * 使用一个额外槽位区分满/空状态:
 *   空: head == tail
 *   满: (head + 1) % cap == tail
 *
 * 内存布局:
 *   [______tail_____head_____]  可读区间 [tail, head)
 *   [_head_________tail__]     可写区间 [head+1, tail) 
 */

struct RingBuffer {
    float* buffer;
    size_t capacity;     /* 实际分配大小 = requested + 1 */
    
    /* 原子指针 */
    std::atomic<size_t> head;   /* 写位置 (生产者推进) */
    std::atomic<size_t> tail;   /* 读位置 (消费者推进) */
};

AudioError ring_buffer_create(size_t capacity, RingBuffer** out_buf)
{
    if (!out_buf || capacity == 0) return AUDIO_ERR_INVALID_PARAM;
    *out_buf = NULL;
    
    RingBuffer* rb = (RingBuffer*)calloc(1, sizeof(RingBuffer));
    if (!rb) return AUDIO_ERR_NO_MEMORY;
    
    /* 多分配一个槽位用于区分满/空 */
    rb->capacity = capacity + 1;
    rb->buffer = (float*)calloc(rb->capacity, sizeof(float));
    if (!rb->buffer) {
        free(rb);
        return AUDIO_ERR_NO_MEMORY;
    }
    
    rb->head.store(0);
    rb->tail.store(0);
    
    *out_buf = rb;
    return AUDIO_OK;
}

size_t ring_buffer_write(RingBuffer* buf, const float* data, size_t count)
{
    if (!buf || !data || count == 0) return 0;
    
    size_t head = buf->head.load(std::memory_order_relaxed);
    size_t tail = buf->tail.load(std::memory_order_acquire);
    
    /* 计算可用空间 (少一个槽位防止full==empty歧义) */
    size_t free_space = (tail + buf->capacity - head - 1) % buf->capacity;
    size_t to_write = count < free_space ? count : free_space;
    
    for (size_t i = 0; i < to_write; ++i) {
        buf->buffer[head] = data[i];
        head = (head + 1) % buf->capacity;
    }
    
    buf->head.store(head, std::memory_order_release);
    return to_write;
}

size_t ring_buffer_read(RingBuffer* buf, float* data, size_t count)
{
    if (!buf || !data || count == 0) return 0;
    
    size_t tail = buf->tail.load(std::memory_order_relaxed);
    size_t head = buf->head.load(std::memory_order_acquire);
    
    /* 计算可读数据量 */
    size_t available = (head + buf->capacity - tail) % buf->capacity;
    size_t to_read = count < available ? count : available;
    
    for (size_t i = 0; i < to_read; ++i) {
        data[i] = buf->buffer[tail];
        tail = (tail + 1) % buf->capacity;
    }
    
    buf->tail.store(tail, std::memory_order_release);
    return to_read;
}

size_t ring_buffer_available(const RingBuffer* buf)
{
    if (!buf) return 0;
    
    size_t head = buf->head.load(std::memory_order_acquire);
    size_t tail = buf->tail.load(std::memory_order_acquire);
    return (head + buf->capacity - tail) % buf->capacity;
}

void ring_buffer_clear(RingBuffer* buf)
{
    if (!buf) return;
    
    size_t h = buf->head.load(std::memory_order_relaxed);
    buf->tail.store(h, std::memory_order_release); /* 读指针追上写指针=空 */
}

void ring_buffer_close(RingBuffer* buf)
{
    if (!buf) return;
    
    free(buf->buffer);
    free(buf);
}


/* ================================================================
 *                     流式播放管线
 * ================================================================
 *
 * 数据流向:
 *   文件 -> AudioDecoder(解码) -> EffectChain(DSP) -> RingBuffer -> 音频输出
 *
 * 使用方式:
 *   1. 创建管线 (pipeline_create)
 *   2. 启动解码线程循环调用 pipeline_pump()
 *   3. 在音频回调中调用 pipeline_pull()
 *   4. 需要跳转时调用 pipeline_seek()
 */

struct StreamPipeline {
    AudioDecoder* decoder;      /* 解码器 (管线拥有所有权) */
    EffectChain* chain;         /* 效果链 (管线不拥有所有权) */
    
    uint64_t block_frames;      /* 每次解码的帧数 */
    AudioInfo info;             /* 输出音频信息 */
    
    RingBuffer* ring;           /* 环形缓冲区 */
    float* scratch_buf;         /* 临时工作缓冲区 */
    
    std::atomic<bool> eof;      /* 是否已到达EOF */
    bool paused;                /* 是否暂停泵送 (seek时使用) */
};

AudioError pipeline_create(AudioDecoder* dec, EffectChain* chain,
                           uint64_t block_frames, double ring_sec,
                           StreamPipeline** out_pipe)
{
    if (!dec || !out_pipe) return AUDIO_ERR_INVALID_PARAM;
    *out_pipe = NULL;
    
    StreamPipeline* pipe = (StreamPipeline*)calloc(1, sizeof(StreamPipeline));
    if (!pipe) return AUDIO_ERR_NO_MEMORY;
    
    pipe->decoder     = dec;
    pipe->chain       = chain;
    pipe->block_frames = block_frames > 0 ? block_frames : 4096;
    pipe->paused      = false;
    pipe->eof.store(false);
    
    /* 获取音频信息 */
    audio_decoder_get_info(dec, &pipe->info);
    
    /* 创建环形缓冲区: 容量 = sampleRate * channels * ring秒数 */
    size_t ring_capacity = (size_t)(pipe->info.sample_rate * pipe->info.channels * ring_sec);
    if (ring_capacity == 0) ring_capacity = 44100 * 2 * 2; /* 默认2秒立体声 */
    
    AudioError err = ring_buffer_create(ring_capacity, &pipe->ring);
    if (err != AUDIO_OK) {
        free(pipe);
        return err;
    }
    
    /* 分配临时缓冲区 */
    size_t scratch_size = (size_t)(pipe->block_frames * pipe->info.channels);
    pipe->scratch_buf = (float*)malloc(scratch_size * sizeof(float));
    if (!pipe->scratch_buf && scratch_size > 0) {
        ring_buffer_close(pipe->ring);
        free(pipe);
        return AUDIO_ERR_NO_MEMORY;
    }
    
    *out_pipe = pipe;
    return AUDIO_OK;
}

const AudioInfo* pipeline_get_info(const StreamPipeline* pipe)
{
    return pipe ? &pipe->info : NULL;
}

bool pipeline_pump(StreamPipeline* pipe)
{
    if (!pipe) return false;
    
    /* 已结束或暂停时不泵送 */
    if (pipe->eof.load()) return false;
    if (pipe->paused) return true; /* 暂停但未结束 */
    
    /* 缓冲超过一半时暂停, 避免空转浪费CPU */
    size_t half_cap = ring_buffer_available(pipe->ring) / 2;
    size_t capacity = pipe->ring->capacity;
    
    while (ring_buffer_available(pipe->ring) < capacity / 2) {
        /* 从解码器读取一块数据 */
        uint64_t got = audio_decoder_read(pipe->decoder, pipe->scratch_buf, 
                                          pipe->block_frames);
        
        if (got == 0) {
            /* 到达文件末尾 */
            pipe->eof.store(true);
            break;
        }
        
        /* 应用DSP效果链 */
        if (pipe->chain) {
            audio_chain_process(pipe->chain, pipe->scratch_buf, got,
                                pipe->info.channels, pipe->info.sample_rate);
        }
        
        /* 写入环形缓冲区 */
        size_t want = (size_t)(got * pipe->info.channels);
        size_t written_total = 0;
        
        while (written_total < want) {
            size_t written = ring_buffer_write(pipe->ring,
                                               pipe->scratch_buf + written_total,
                                               want - written_total);
            written_total += written;
            
            if (written == 0) {
                /* 缓冲已满, 等待消费者消费后再试 */
                break;
            }
        }
    }
    
    return !pipe->eof.load();
}

uint64_t pipeline_pull(StreamPipeline* pipe, float* buffer, uint64_t frame_count)
{
    if (!pipe || !buffer || frame_count == 0) return 0;
    
    size_t want = (size_t)(frame_count * pipe->info.channels);
    size_t got = ring_buffer_read(pipe->ring, buffer, want);
    
    /* 不足部分补零 (underrun保护/欠载静音) */
    for (size_t i = got; i < want; ++i) {
        buffer[i] = 0.0f;
    }
    
    return frame_count; /* 总是返回请求的帧数 (含补零部分) */
}

/*
 * Seek流程:
 *   1. 设置暂停标志, 阻止pump继续写入旧数据
 *   2. 清空环形缓冲区 (丢弃所有残留数据)
 *   3. Seek解码器到目标位置
 *   4. 重置效果链状态
 *   5. 取消暂停, 允许pump继续
 *
 * 注意: pull端不需要特殊处理, 因为清空缓冲后pull会自动补零直到新数据到来.
 *       这会产生短暂静音, 但比播放错误位置的数据要好得多.
 */
AudioError pipeline_seek(StreamPipeline* pipe, uint64_t frame)
{
    if (!pipe) return AUDIO_ERR_INVALID_PARAM;
    
    /* 1. 暂停泵送 */
    pipe->paused = true;
    
    /* 给一点时间让pump线程看到暂停标志并停止 */
    /* (实际项目中可能需要更精确的同步, 这里简化处理) */
    
    /* 2. 清空环形缓冲区 */
    ring_buffer_clear(pipe->ring);
    
    /* 3. Seek解码器 */
    AudioError err = audio_decoder_seek(pipe->decoder, frame);
    if (err != AUDIO_OK) {
        pipe->paused = false;
        return err;
    }
    
    /* 4. 重置效果链 */
    if (pipe->chain) {
        audio_chain_reset(pipe->chain);
    }
    
    /* 5. 重置EOF标志 */
    pipe->eof.store(false);
    
    /* 6. 取消暂停 */
    pipe->paused = false;
    
    return AUDIO_OK;
}

bool pipeline_finished(const StreamPipeline* pipe)
{
    if (!pipe) return true;
    return pipe->eof.load() && (ring_buffer_available(pipe->ring) == 0);
}

void pipeline_close(StreamPipeline* pipe)
{
    if (!pipe) return;
    
    audio_decoder_close(pipe->decoder);
    /* 不释放chain, 由调用者管理 */
    ring_buffer_close(pipe->ring);
    
    if (pipe->scratch_buf) {
        free(pipe->scratch_buf);
    }
    
    free(pipe);
}
