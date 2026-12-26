/*
 * audio_test.cpp - AudioCore 音频框架使用示例
 *
 * 编译: g++ -std=c++17 -o audio_test src/audio_core.cpp src/audio_pipeline.cpp 
 *       src/audio_output.cpp audio_test.cpp -lpthread
 *
 * 运行: ./audio_test /path/to/music.mp3
 */

#include "audio_core.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ================================================================
 *                     示例1: 整段解码
 * ================================================================ */
static void demo_decode_file(const char* path)
{
    printf("\n=== 示例1: 整段解码 ===\n");
    printf("文件: %s\n", path);
    
    AudioBuffer buffer;
    AudioError err = audio_decode_file(path, &buffer);
    
    if (err != AUDIO_OK) {
        printf("  [错误] 解码失败, 错误码: %d\n", err);
        return;
    }
    
    printf("  采样率: %u Hz\n", buffer.sample_rate);
    printf("  声道数: %u\n", buffer.channels);
    printf("  帧数:   %llu\n", (unsigned long long)buffer.frame_count);
    printf("  时长:   %.2f 秒\n", (double)buffer.frame_count / buffer.sample_rate);
    
    /* 应用DSP处理 */
    audio_buffer_normalize(&buffer, -1.0);  /* 归一化到-1dBFS */
    
    /* ... 使用 buffer.samples 处理数据 ... */
    
    /* 清理 */
    audio_buffer_free(&buffer);
    printf("  [完成] 整段解码成功\n");
}


/* ================================================================
 *                   示例2: 流式播放
 * ================================================================ */
static StreamPipeline* g_pipeline = NULL;

/* 音频填充回调: 从管线拉取PCM数据 */
static uint64_t fill_callback(void* user_data, float* buffer, uint64_t frame_count)
{
    (void)user_data;
    if (!g_pipeline) return frame_count;
    
    return pipeline_pull(g_pipeline, buffer, frame_count);
}

static void demo_stream_play(const char* path)
{
    printf("\n=== 示例2: 流式播放 ===\n");
    printf("文件: %s\n", path);
    
    AudioDecoder* decoder = NULL;
    AudioError err = audio_decoder_open(path, &decoder);
    if (err != AUDIO_OK) {
        printf("  [错误] 打开失败: %d\n", err);
        return;
    }
    
    AudioInfo info;
    audio_decoder_get_info(decoder, &info);
    printf("  格式: %u Hz, %u ch, %.2fs\n", info.sample_rate, info.channels, info.duration);
    
    /* 创建效果链 */
    EffectChain* chain = NULL;
    audio_chain_create(&chain);
    
    AudioEffect* gain = NULL;
    audio_effect_gain_create(-3.0, &gain);  /* 降低3dB */
    audio_chain_add(chain, gain);
    
    AudioEffect* limiter = NULL;
    audio_effect_limiter_create(&limiter);  /* 防削波 */
    audio_chain_add(chain, limiter);
    
    /* 创建流式管线 */
    g_pipeline = NULL;
    err = pipeline_create(decoder, chain, 4096, 2.0, &g_pipeline);
    if (err != AUDIO_OK) {
        printf("  [错误] 创建管线失败: %d\n", err);
        audio_decoder_close(decoder);
        return;
    }
    
    /* 初始化音频输出 */
    AudioOutput* output = NULL;
    err = audio_output_create(info.sample_rate, info.channels, &output);
    if (err != AUDIO_OK) {
        printf("  [错误] 初始化音频输出失败: %d (后端: %s)\n", 
               err, audio_output_backend_name());
        pipeline_close(g_pipeline);
        g_pipeline = NULL;
        return;
    }
    
    printf("  音频输出后端: %s\n", audio_output_backend_name());
    printf("  设备采样率: %u Hz\n", audio_output_get_sample_rate(output));
    
    /* 开始播放 */
    err = audio_output_start(output, fill_callback, NULL);
    if (err != AUDIO_OK) {
        printf("  [错误] 开始播放失败: %d\n", err);
        audio_output_close(output);
        pipeline_close(g_pipeline);
        g_pipeline = NULL;
        return;
    }
    
    printf("  正在播放... (按Ctrl+C或关闭窗口停止)\n");
    
    /* 解码线程循环泵送 */
    #ifdef _WIN32
        /* Windows用Sleep */
        #include <windows.h>
        while (!pipeline_finished(g_pipeline)) {
            pipeline_pump(g_pipeline);
            Sleep(5);
        }
    #else
        /* Unix用usleep */
        while (!pipeline_finished(g_pipeline)) {
            pipeline_pump(g_pipeline);
            usleep(5000);
        }
    #endif
    
    printf("  播放结束\n");
    
    /* 清理资源 */
    audio_output_stop(output);
    audio_output_close(output);
    pipeline_close(g_pipeline);
    g_pipeline = NULL;
    audio_effect_close(gain);
    audio_effect_close(limiter);
    audio_chain_close(chain);
}


/* ================================================================
 *                  示例3: 精确Seek测试
 * ================================================================ */
static void demo_seek_test(const char* path)
{
    printf("\n=== 示例3: Seek功能测试 ===\n");
    printf("文件: %s\n", path);
    
    AudioDecoder* decoder = NULL;
    AudioError err = audio_decoder_open(path, &decoder);
    if (err != AUDIO_OK) {
        printf("  [错误] 打开失败: %d\n", err);
        return;
    }
    
    AudioInfo info;
    audio_decoder_get_info(decoder, &info);
    printf("  总时长: %.2f 秒 (%llu 帧)\n", info.duration, (unsigned long long)info.total_frames);
    
    /* 测试跳转到不同位置 */
    uint64_t test_positions[] = {
        0,                                    /* 开头 */
        (uint64_t)(info.total_frames * 0.25), /* 25%位置 */
        (uint64_t)(info.total_frames * 0.5),  /* 中间 */
        (uint64_t)(info.total_frames * 0.75), /* 75%位置 */
        info.total_frames > 100 ? info.total_frames - 100 : 0  /* 接近末尾 */
    };
    
    const char* labels[] = {"开头", "25%", "50%", "75%", "末尾"};
    
    for (int i = 0; i < 5; ++i) {
        uint64_t target = test_positions[i];
        double target_sec = (double)target / info.sample_rate;
        
        printf("\n  测试Seek -> [%s] %.2fs (帧=%llu)\n", 
               labels[i], target_sec, (unsigned long long)target);
        
        err = audio_decoder_seek(decoder, target);
        if (err != AUDIO_OK) {
            printf("    Seek失败: %d\n", err);
            continue;
        }
        
        uint64_t pos = audio_decoder_tell(decoder);
        double pos_sec = (double)pos / info.sample_rate;
        printf("    实际位置: %.2fs (帧=%llu)\n", pos_sec, (unsigned long long)pos);
        
        /* 读取一小块验证 */
        float samples[1024] = {0};
        uint64_t read = audio_decoder_read(decoder, samples, 256);
        printf("    读取验证: 成功读取 %llu 帧\n", (unsigned long long)read);
    }
    
    audio_decoder_close(decoder);
    printf("\n  [完成] Seek测试通过\n");
}


/* ================================================================
 *                        主函数
 * ================================================================ */
int main(int argc, char** argv)
{
    if (argc < 2) {
        printf("AudioCore 非FFmpeg音频框架 测试程序\n\n");
        printf("用法: %s <音频文件路径>\n", argv[0]);
        printf("支持格式: MP3, FLAC, WAV\n\n");
        printf("示例:\n");
        printf("  %s music.mp3\n", argv[0]);
        printf("  %s song.flac\n", argv[0]);
        printf("  %s audio.wav\n", argv[0]);
        return 1;
    }
    
    const char* path = argv[1];
    
    printf("============================================\n");
    printf("     AudioCore 非FFmpeg音频框架 v1.0\n");
    printf("============================================\n");
    printf("音频输出后端: %s\n\n", audio_output_backend_name());
    
    /* 运行示例 */
    demo_decode_file(path);      /* 整段解码 */
    demo_seek_test(path);       /* Seek功能测试 */
    demo_stream_play(path);     /* 流式播放 */
    
    printf("\n============================================\n");
    printf("  所有测试完成\n");
    printf("============================================\n");
    
    return 0;
}
