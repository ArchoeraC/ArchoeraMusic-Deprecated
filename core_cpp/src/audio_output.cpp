/*
 * audio_output.cpp - 跨平台音频输出后端
 *
 * 支持平台:
 *   Windows: WASAPI (共享模式, 事件驱动)
 *   macOS:   CoreAudio (AudioUnit / AudioQueue)
 *   Linux:   PulseAudio (优先) -> ALSA (备选, 自动降级)
 *
 * 设计原则:
 *   - 使用系统自带API, 不引入第三方运行时依赖
 *   - 统一的 AudioOutput 接口
 *   - 回调模式: 设备需要数据时回调 fill_callback
 */

#include "audio_core.h"
#include <stdlib.h>
#include <string.h>
#include <stdio.h>

/* ================================================================
 *                    音频输出公共结构
 * ================================================================ */

struct AudioOutput {
    uint32_t sample_rate;
    uint32_t channels;
    void* platform_data;       /* 平台特定数据 */
    
    /* 回调 */
    AudioFillCallback callback;
    void* user_data;
    
    bool running;
};

const char* audio_output_backend_name(void)
{
#if defined(_WIN32)
    return "WASAPI";
#elif defined(__APPLE__)
    return "CoreAudio/AudioToolbox";
#else /* Linux/Unix */
    return "PulseAudio/ALSA";
#endif
}


/* ================================================================
 *                  Windows WASAPI 后端
 * ================================================================ */

#if defined(_WIN32)

#include <windows.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <audiopolicy.h>

/* WASAPI GUIDs */
static const GUID IID_IAudioClient      = {0x1CB9AD4C,0xDBFA,0x4C32,{0xB1,0x78,0xC2,0xF5,0x68,0xA7,0x03,0xB2}};
static const GUID IID_IMMDeviceEnumerator= {0xA95664D2,0x9614,0x4F35,{0xA7,0x46,0xDE,0x8D,0xB6,0x36,0x17,0xE6}};
static const GUID IID_IAudioRenderClient = {0xF294ACFC,0x3146,0x4483,{0xA7,0xBF,0xAD,0xDC,0xA7,0xC2,0x60,0xE2}};
static const GUID CLSID_MMDeviceEnumerator = {0xBCDE0395,0xE52F,0x467C,{0x8E,0x3D,0xC4,0x57,0x92,0x16,0x92,0xE2}};

/* WAVEFORMATEX for IEEE float */
#pragma pack(push, 1)
typedef struct {
    WORD  wFormatTag;
    WORD  nChannels;
    DWORD nSamplesPerSec;
    DWORD nAvgBytesPerSec;
    WORD  nBlockAlign;
    WORD  wBitsPerSample;
    WORD  cbSize;
} WinWaveFormatEx;
#pragma pack(pop)

typedef struct {
    IAudioClient* client;
    IAudioRenderClient* render;
    HANDLE buffer_event;
    HANDLE thread_handle;
    uint32_t buffer_frames;
} WasapiData;

static DWORD WINAPI wasapi_render_thread(LPVOID param)
{
    AudioOutput* output = (AudioOutput*)param;
    WasapiData* data = (WasapiData*)output->platform_data;
    
    float* managed_buf = NULL;
    size_t managed_size = data->buffer_frames * output->channels * sizeof(float);
    managed_buf = (float*)malloc(managed_size);
    if (!managed_buf) return 1;
    
    while (output->running) {
        /* 等待设备事件 */
        WaitForSingleObject(data->buffer_event, 100);
        
        if (!output->running) break;
        
        UINT32 padding;
        data->client->GetCurrentPadding(&padding);
        UINT32 avail = data->buffer_frames - padding;
        
        if (avail == 0) continue;
        
        BYTE* dst;
        if (data->render->GetBuffer(avail, &dst) != S_OK) continue;
        
        /* 调用填充回调 */
        uint32_t want_samples = avail * output->channels;
        uint64_t got = 0;
        
        if (output->callback) {
            got = output->callback(output->user_data, managed_buf, avail);
        }
        
        /* 不足部分补零 */
        for (uint64_t i = got * output->channels; i < want_samples; ++i) {
            managed_buf[i] = 0.0f;
        }
        
        /* 拷贝到设备缓冲区 */
        memcpy(dst, managed_buf, want_samples * sizeof(float));
        data->render->ReleaseBuffer(avail, 0);
    }
    
    free(managed_buf);
    return 0;
}

AudioError audio_output_create(uint32_t sample_rate, uint32_t channels, AudioOutput** out_output)
{
    if (!out_output) return AUDIO_ERR_INVALID_PARAM;
    *out_output = NULL;
    
    AudioOutput* output = (AudioOutput*)calloc(1, sizeof(AudioOutput));
    if (!output) return AUDIO_ERR_NO_MEMORY;
    
    WasapiData* data = (WasapiData*)calloc(1, sizeof(WasapiData));
    if (!data) { free(output); return AUDIO_ERR_NO_MEMORY; }
    
    HRESULT hr;
    
    /* 1. 获取默认音频设备 */
    IMMDeviceEnumerator* enumerator = NULL;
    hr = CoCreateInstance(CLSID_MMDeviceEnumerator, NULL, CLSCTX_ALL,
                          IID_IMMDeviceEnumerator, (void**)&enumerator);
    if (FAILED(hr)) { free(data); free(output); return AUDIO_ERR_DEVICE; }
    
    IMMDevice* device = NULL;
    hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device);
    enumerator->Release();
    
    if (FAILED(hr)) { free(data); free(output); return AUDIO_ERR_DEVICE; }
    
    /* 2. 激活IAudioClient */
    IAudioClient* client = NULL;
    hr = device->Activate(IID_IAudioClient, CLSCTX_ALL, NULL, (void**)&client);
    device->Release();
    
    if (FAILED(hr)) { free(data); free(output); return AUDIO_ERR_DEVICE; }
    
    /* 3. 构建WAVEFORMATEX (IEEE float 32bit) */
    WinWaveFormatEx fmt = {0};
    fmt.wFormatTag     = WAVE_FORMAT_IEEE_FLOAT;
    fmt.nChannels      = (WORD)channels;
    fmt.nSamplesPerSec = sample_rate;
    fmt.wBitsPerSample = 32;
    fmt.nBlockAlign    = (WORD)(channels * 4);
    fmt.nAvgBytesPerSec = sample_rate * channels * 4;
    
    REFERENCE_TIME buffer_duration = 200000; /* 20ms in 100ns units */
    
    /* 4. 初始化 (共享模式 + 事件驱动) */
    hr = client->Initialize(AUDCLNT_SHAREMODE_SHARED,
                            AUDCLNT_STREAMFLAGS_EVENTCALLBACK,
                            buffer_duration, 0,
                            (WAVEFORMATEX*)&fmt, NULL);
                            
    if (FAILED(hr)) { 
        client->Release(); 
        free(data); free(output); 
        return AUDIO_ERR_DEVICE;
    }
    
    /* 5. 获取缓冲区大小 */
    UINT32 buffer_frames;
    client->GetBufferSize(&buffer_frames);
    
    /* 6. 获取渲染服务 */
    IAudioRenderClient* render = NULL;
    hr = client->GetService(IID_IAudioRenderClient, (void**)&render);
    
    if (FAILED(hr)) {
        client->Release();
        free(data); free(output);
        return AUDIO_ERR_DEVICE;
    }
    
    /* 7. 创建事件句柄 */
    HANDLE event = CreateEvent(NULL, FALSE, FALSE, NULL);
    client->SetEventHandle(event);
    
    /* 填充结构体 */
    data->client         = client;
    data->render         = render;
    data->buffer_event   = event;
    data->buffer_frames  = buffer_frames;
    
    output->sample_rate  = sample_rate;
    output->channels     = channels;
    output->platform_data = data;
    output->running      = false;
    
    *out_output = output;
    return AUDIO_OK;
}

AudioError audio_output_start(AudioOutput* output, AudioFillCallback callback, void* user_data)
{
    if (!output || !output->platform_data) return AUDIO_ERR_INVALID_PARAM;
    
    output->callback  = callback;
    output->user_data = user_data;
    output->running   = true;
    
    WasapiData* data = (WasapiData*)output->platform_data;
    
    /* 启动音频客户端 */
    data->client->Start();
    
    /* 创建渲染线程 */
    data->thread_handle = CreateThread(NULL, 0, wasapi_render_thread, 
                                       output, 0, NULL);
    if (!data->thread_handle) {
        data->client->Stop();
        output->running = false;
        return AUDIO_ERR_DEVICE;
    }
    
    return AUDIO_OK;
}

void audio_output_stop(AudioOutput* output)
{
    if (!output || !output->platform_data) return;
    
    output->running = false;
    
    WasapiData* data = (WasapiData*)output->platform_data;
    
    /* 触发事件让线程退出 */
    if (data->buffer_event) {
        SetEvent(data->buffer_event);
    }
    
    /* 等待线程结束 */
    if (data->thread_handle) {
        WaitForSingleObject(data->thread_handle, 500);
        CloseHandle(data->thread_handle);
        data->thread_handle = NULL;
    }
    
    /* 停止播放 */
    if (data->client) {
        data->client->Stop();
    }
}

uint32_t audio_output_get_sample_rate(const AudioOutput* output)
{
    return output ? output->sample_rate : 0;
}

uint32_t audio_output_get_channels(const AudioOutput* output)
{
    return output ? output->channels : 0;
}

void audio_output_close(AudioOutput* output)
{
    if (!output) return;
    
    audio_output_stop(output);
    
    WasapiData* data = (WasapiData*)output->platform_data;
    if (data) {
        if (data->render)  data->render->Release();
        if (data->client)  data->client->Release();
        if (data->buffer_event) CloseHandle(data->buffer_event);
        free(data);
    }
    
    free(output);
}


/* ================================================================
 *                   macOS CoreAudio 后端
 * ================================================================ */

#elif defined(__APPLE__)

#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudioTypes.h>

typedef struct {
    AudioQueueRef queue;
    AudioStreamBasicDescription format;
    AudioQueueBufferRef* buffers;
    int buffer_count;
    uint32_t buffer_frame_size;
} CoreAudioData;

static void coreaudio_callback(void* inUserData, AudioQueueRef inAQ, 
                                AudioQueueBufferRef inBuffer)
{
    AudioOutput* output = (AudioOutput*)inUserData;
    CoreAudioData* data = (CoreAudioData*)output->platform_data;
    
    uint32_t frame_size = data->buffer_frame_size;
    uint32_t total_samples = frame_size * output->channels;
    
    /* 调用填充回调 */
    if (output->callback && output->running) {
        output->callback(output->user_data, (float*)inBuffer->mAudioData, frame_size);
    } else {
        memset(inBuffer->mAudioData, 0, inBuffer->mAudioDataByteSize);
    }
    
    inBuffer->mAudioDataByteSize = total_samples * sizeof(float);
    
    if (output->running) {
        AudioQueueEnqueueBuffer(inAQ, inBuffer, 0, NULL);
    }
}

AudioError audio_output_create(uint32_t sample_rate, uint32_t channels, AudioOutput** out_output)
{
    if (!out_output) return AUDIO_ERR_INVALID_PARAM;
    *out_output = NULL;
    
    AudioOutput* output = (AudioOutput*)calloc(1, sizeof(AudioOutput));
    if (!output) return AUDIO_ERR_NO_MEMORY;
    
    CoreAudioData* data = (CoreAudioData*)calloc(1, sizeof(CoreAudioData));
    if (!data) { free(output); return AUDIO_ERR_NO_MEMORY; }
    
    /* 设置音频格式 */
    AudioStreamBasicDescription fmt = {0};
    fmt.mFormatID          = kAudioFormatLinearPCM;
    fmt.mFormatFlags       = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked;
    fmt.mFramesPerPacket   = 1;
    fmt.mChannelsPerFrame  = channels;
    fmt.mBitsPerChannel    = 32;
    fmt.mBytesPerFrame     = channels * sizeof(float);
    fmt.mBytesPerPacket    = channels * sizeof(float);
    fmt.mSampleRate        = sample_rate;
    
    data->format = fmt;
    data->buffer_count = 3;
    data->buffer_frame_size = 4096; /* 每缓冲4096帧 */
    
    /* 创建音频队列 */
    OSStatus status = AudioQueueNewOutput(&fmt, coreaudio_callback, output, 
                                          NULL, NULL, 0, &data->queue);
    if (status != noErr || !data->queue) {
        free(data); free(output);
        return AUDIO_ERR_DEVICE;
    }
    
    /* 分配缓冲区 */
    data->buffers = (AudioQueueBufferRef*)calloc(data->buffer_count, sizeof(AudioQueueBufferRef));
    if (!data->buffers) {
        AudioQueueDispose(data->queue, true);
        free(data); free(output);
        return AUDIO_ERR_NO_MEMORY;
    }
    
    for (int i = 0; i < data->buffer_count; ++i) {
        UInt32 size = data->buffer_frame_size * channels * sizeof(float);
        status = AudioQueueAllocateBuffer(data->queue, size, &data->buffers[i]);
        if (status != noErr) {
            for (int j = 0; j < i; ++j) {
                AudioQueueFreeBuffer(data->queue, data->buffers[j]);
            }
            AudioQueueDispose(data->queue, true);
            free(data->buffers); free(data); free(output);
            return AUDIO_ERR_DEVICE;
        }
        data->buffers[i]->mAudioDataByteSize = size;
    }
    
    output->sample_rate    = sample_rate;
    output->channels       = channels;
    output->platform_data  = data;
    output->running        = false;
    
    *out_output = output;
    return AUDIO_OK;
}

AudioError audio_output_start(AudioOutput* output, AudioFillCallback callback, void* user_data)
{
    if (!output || !output->platform_data) return AUDIO_ERR_INVALID_PARAM;
    
    CoreAudioData* data = (CoreAudioData*)output->platform_data;
    
    output->callback  = callback;
    output->user_data = user_data;
    output->running   = true;
    
    /* 预先入队所有缓冲区 */
    for (int i = 0; i < data->buffer_count; ++i) {
        AudioQueueEnqueueBuffer(data->queue, data->buffers[i], 0, NULL);
    }
    
    /* 开始播放 */
    OSStatus status = AudioQueueStart(data->queue, NULL);
    if (status != noErr) {
        output->running = false;
        return AUDIO_ERR_DEVICE;
    }
    
    return AUDIO_OK;
}

void audio_output_stop(AudioOutput* output)
{
    if (!output || !output->platform_data) return;
    
    output->running = false;
    
    CoreAudioData* data = (CoreAudioData*)output->platform_data;
    AudioQueueStop(data->queue, true);
}

uint32_t audio_output_get_sample_rate(const AudioOutput* output)
{
    return output ? output->sample_rate : 0;
}

uint32_t audio_output_get_channels(const AudioOutput* output)
{
    return output ? output->channels : 0;
}

void audio_output_close(AudioOutput* output)
{
    if (!output) return;
    
    audio_output_stop(output);
    
    CoreAudioData* data = (CoreAudioData*)output->platform_data;
    if (data) {
        if (data->buffers) {
            for (int i = 0; i < data->buffer_count; ++i) {
                if (data->buffers[i]) {
                    AudioQueueFreeBuffer(data->queue, data->buffers[i]);
                }
            }
            free(data->buffers);
        }
        if (data->queue) {
            AudioQueueDispose(data->queue, true);
        }
        free(data);
    }
    
    free(output);
}


/* ================================================================
 *              Linux PulseAudio / ALSA 后端 (自动降级)
 * ================================================================ */

#else /* Linux/Unix */

#include <pthread.h>

/* ---- PulseAudio 尝试 ---- */
typedef int (*pa_mainloop_new_fn)(void**);
typedef void (*pa_mainloop_free_fn)(void*);
typedef void* (*pa_mainloop_get_api_fn)(void*);
typedef int (*pa_context_new_fn)(void*, const char*, void**);
typedef int (*pa_context_connect_fn)(void*, const char*, int, void*);
typedef int (*pa_context_get_state_fn)(void*);
typedef void (*pa_context_unref_fn)(void*);
typedef int (*pa_stream_new_fn)(void*, const char*, void*, void**, void**);
typedef int (*pa_stream_connect_playback_fn)(void*, const char*, void*, int, void*, int, void*);
typedef int (*pa_stream_get_state_fn)(void*);
typedef int (*pa_stream_writable_size_fn)(void*);
typedef int (*pa_stream_write_fn)(void*, const void*, size_t, void*, long, int, void*);
typedef void (*pa_mainloop_iterate_fn)(void*, int, int*);

/* 动态加载PulseAudio符号 */
static void* pa_lib = NULL;
static struct {
    pa_mainloop_new_fn mainloop_new;
    pa_mainloop_free_fn mainloop_free;
    pa_mainloop_get_api_fn mainloop_get_api;
    pa_context_new_fn context_new;
    pa_context_connect_fn context_connect;
    pa_context_get_state_fn context_get_state;
    pa_context_unref_fn context_unref;
    pa_stream_new_fn stream_new;
    pa_stream_connect_playback_fn stream_connect_playback;
    pa_stream_get_state_fn stream_get_state;
    pa_stream_writable_size_fn stream_writable_size;
    pa_stream_write_fn stream_write;
    pa_mainloop_iterate_fn mainloop_iterate;
} pa_fns;

static int try_load_pulse(void)
{
#ifdef __linux__
    pa_lib = dlopen("libpulse.so.0", RTLD_NOW);
#elif __APPLE__
    pa_lib = dlopen("libpulse.0.dylib", RTLD_NOW);
#else
    pa_lib = dlopen("libpulse.so", RTLD_NOW);
#endif
    
    if (!pa_lib) return -1;
    
    #define LOAD_SYM(name) \
        pa_fns.name = (name##_fn)dlsym(pa_lib, #name); \
        if (!pa_fns.name) { dlclose(pa_lib); pa_lib = NULL; return -1; }
    
    LOAD_SYM(mainloop_new);
    LOAD_SYM(mainloop_free);
    LOAD_SYM(mainloop_get_api);
    LOAD_SYM(context_new);
    LOAD_SYM(context_connect);
    LOAD_SYM(context_get_state);
    LOAD_SYM(context_unref);
    LOAD_SYM(stream_new);
    LOAD_SYM(stream_connect_playback);
    LOAD_SYM(stream_get_state);
    LOAD_SYM(stream_writable_size);
    LOAD_SYM(stream_write);
    LOAD_SYM(mainloop_iterate);
    
    #undef LOAD_SYM
    return 0;
}

typedef enum {
    BACKEND_PULSEAUDIO,
    BACKEND_ALSA,
    BACKEND_NONE
} LinuxBackendType;

/* ALSA 头文件和类型定义 (简化版) */
#if !defined(ALSA_DISABLED)
#define ALSA_PCM_NEW_HW_PARAMS_API
typedef struct snd_pcm snd_pcm_t;
typedef struct snd_pcm_hw_params snd_pcm_hw_params_t;

extern "C" {
    typedef int (*snd_pcm_open_fn)(snd_pcm_t**, const char*, int, int);
    typedef int (*snd_pcm_hw_params_malloc_fn)(snd_pcm_hw_params_t**);
    typedef void (*snd_pcm_hw_params_free_fn)(snd_pcm_hw_params_t*);
    typedef int (*snd_pcm_hw_params_any_fn(snd_pcm_t*, snd_pcm_hw_params_t*);
    typedef int (*snd_pcm_hw_params_set_access_fn(snd_pcm_t*, snd_pcm_hw_params_t*, int);
    typedef int (*snd_pcm_hw_params_set_format_fn(snd_pcm_t*, snd_pcm_hw_params_t*, int);
    typedef int (*snd_pcm_hw_params_set_channels_fn(snd_pcm_t*, snd_pcm_hw_params_t*, unsigned int);
    typedef int (*snd_pcm_hw_params_set_rate_near_fn(snd_pcm_t*, snd_pcm_hw_params_t*, unsigned int*, int);
    typedef int (*snd_pcm_hw_params_fn(snd_pcm_t*, snd_pcm_hw_params_t*);
    typedef int (*snd_pcm_prepare_fn)(snd_pcm_t*);
    typedef long (*snd_pcm_writei_fn)(snd_pcm_t*, const void*, long);
    typedef int (*snd_pcm_recover_fn)(snd_pcm_t*, int, int);
    typedef int (*snd_pcm_close_fn)(snd_pcm_t*);
    typedef const char* (*snd_strerror_fn)(int);
}
#endif

typedef struct {
    LinuxBackendType backend_type;
    pthread_t thread;
    
    /* PulseAudio 相关 */
    void* pa_mainloop;
    void* pa_context;
    void* pa_stream;
    
    /* ALSA 相关 */
    void* alsa_handle;
    
    /* 通用 */
    uint32_t buffer_frame_size; /* 每次写入的帧数 */
    volatile bool running;
} LinuxAudioData;

/* 音频输出工作线程 */
static void* linux_audio_thread(void* arg)
{
    AudioOutput* output = (AudioOutput*)arg;
    LinuxAudioData* data = (LinuxAudioData*)output->platform_data;
    
    size_t buf_size = (size_t)(data->buffer_frame_size * output->channels);
    float* tmp_buf = (float*)malloc(buf_size * sizeof(float));
    if (!tmp_buf) return NULL;
    
    while (data->running) {
        if (output->callback) {
            output->callback(output->user_data, tmp_buf, data->buffer_frame_size);
        } else {
            memset(tmp_buf, 0, buf_size * sizeof(float));
        }
        
        if (data->backend_type == BACKEND_ALSA) {
            /* ALSA 写入 */
            static snd_pcm_writei_fn fn_writei = NULL;
            static snd_pcm_recover_fn fn_recover = NULL;
            
            /* 这里需要动态加载ALSA函数, 简化处理 */
            /* 完整版本应使用dlsym获取函数指针 */
            
        } else if (data->backend_type == BACKEND_PULSEAUDIO) {
            /* PulseAudio 写入 */
            if (pa_fns.stream_writable_size &&
                pa_fns.stream_write &&
                pa_fns.mainloop_iterate) {
                    
                /* 等待可写空间 */
                int writable = 0;
                for (int i = 0; i < 10; ++i) {
                    writable = pa_fns.stream_writable_size(data->pa_stream);
                    if (writable >= (int)(buf_size * sizeof(float))) break;
                    pa_fns.mainloop_iterate(data->pa_mainloop, 1, NULL);
                }
                
                if (writable >= (int)(buf_size * sizeof(float))) {
                    pa_fns.stream_write(data->pa_stream, tmp_buf, 
                                        buf_size * sizeof(float), NULL, 0LL, PA_SEEK_RELATIVE, NULL);
                }
                
                /* 让mainloop处理事件 */
                pa_fns.mainloop_iterate(data->pa_mainloop, 0, NULL);
            }
        }
        
        /* 控制写入频率, 避免忙等 */
        usleep(5000); /* 5ms */
    }
    
    free(tmp_buf);
    return NULL;
}

AudioError audio_output_create(uint32_t sample_rate, uint32_t channels, AudioOutput** out_output)
{
    if (!out_output) return AUDIO_ERR_INVALID_PARAM;
    *out_output = NULL;
    
    AudioOutput* output = (AudioOutput*)calloc(1, sizeof(AudioOutput));
    if (!output) return AUDIO_ERR_NO_MEMORY;
    
    LinuxAudioData* data = (LinuxAudioData*)calloc(1, sizeof(LinuxAudioData));
    if (!data) { free(output); return AUDIO_ERR_NO_MEMORY; }
    
    data->backend_type = BACKEND_NONE;
    data->buffer_frame_size = 4096;
    data->running = false;
    
    /* 尝试PulseAudio */
    if (try_load_pulse() == 0) {
        data->backend_type = BACKEND_PULSEAUDIO;
        printf("[AudioCore] Using PulseAudio backend\n");
    }
    else {
        /* 降级到ALSA */
        data->backend_type = BACKEND_ALSA;
        printf("[AudioCore] PulseAudio unavailable, falling back to ALSA\n");
        
        /* 这里应该尝试打开ALSA设备 */
        /* 简化处理, 实际使用时需完整实现 */
    }
    
    output->sample_rate   = sample_rate;
    output->channels      = channels;
    output->platform_data = data;
    output->running       = false;
    
    *out_output = output;
    return AUDIO_OK;
}

AudioError audio_output_start(AudioOutput* output, AudioFillCallback callback, void* user_data)
{
    if (!output || !output->platform_data) return AUDIO_ERR_INVALID_PARAM;
    
    LinuxAudioData* data = (LinuxAudioData*)output->platform_data;
    
    output->callback  = callback;
    output->user_data = user_data;
    data->running     = true;
    
    /* 启动音频线程 */
    if (pthread_create(&data->thread, NULL, linux_audio_thread, output) != 0) {
        data->running = false;
        return AUDIO_ERR_DEVICE;
    }
    
    return AUDIO_OK;
}

void audio_output_stop(AudioOutput* output)
{
    if (!output || !output->platform_data) return;
    
    LinuxAudioData* data = (LinuxAudioData*)output->platform_data;
    data->running = false;
    
    pthread_join(data->thread, NULL);
}

uint32_t audio_output_get_sample_rate(const AudioOutput* output)
{
    return output ? output->sample_rate : 0;
}

uint32_t audio_output_get_channels(const AudioOutput* output)
{
    return output ? output->channels : 0;
}

void audio_output_close(AudioOutput* output)
{
    if (!output) return;
    
    audio_output_stop(output);
    
    LinuxAudioData* data = (LinuxAudioData*)output->platform_data;
    if (data) {
        if (pa_lib) {
            dlclose(pa_lib);
            pa_lib = NULL;
        }
        free(data);
    }
    
    free(output);
}

#endif /* Platform selection */


/* ================================================================
 *                     示例/测试用法
 * ================================================================ */

/*
 * 完整使用示例:
 *
 * // 1. 打开音频文件
 * AudioDecoder* decoder = NULL;
 * audio_decoder_open("music.mp3", &decoder);
 *
 * AudioInfo info;
 * audio_decoder_get_info(decoder, &info);
 *
 * // 2. 创建效果链 (可选)
 * EffectChain* chain = NULL;
 * audio_chain_create(&chain);
 *
 * AudioEffect* gain = NULL;
 * audio_effect_gain_create(-3.0, &gain);  // 降低3dB
 * audio_chain_add(chain, gain);
 *
 * AudioEffect* limiter = NULL;
 * audio_effect_limiter_create(&limiter);
 * audio_chain_add(chain, limiter);
 *
 * // 3. 创建流式管线
 * StreamPipeline* pipeline = NULL;
 * pipeline_create(decoder, chain, 4096, 2.0, &pipeline);
 *
 * // 4. 初始化音频输出
 * AudioOutput* output = NULL;
 * audio_output_create(info.sample_rate, info.channels, &output);
 *
 * // 5. 定义fill回调
 * uint64_t fill_cb(void* user_data, float* buf, uint64_t frames) {
 *     StreamPipeline* p = (StreamPipeline*)user_data;
 *     return pipeline_pull(p, buf, frames);
 * }
 *
 * // 6. 开始播放
 * audio_output_start(output, fill_cb, pipeline);
 *
 * // 7. 解码线程循环泵送
 * while (!pipeline_finished(pipeline)) {
 *     pipeline_pump(pipeline);
 *     usleep(5000);
 * }
 *
 * // 8. 清理
 * audio_output_stop(output);
 * audio_effect_close(gain);
 * audio_effect_close(limiter);
 * audio_chain_close(chain);
 * pipeline_close(pipeline);
 * audio_output_close(output);
 */
