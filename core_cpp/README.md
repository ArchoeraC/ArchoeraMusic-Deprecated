# AudioCore - 非FFmpeg音频处理框架

一个轻量级、跨平台的音频解码和处理框架，**不依赖 FFmpeg**，使用公共领域（Public Domain）的单头文件库实现 MP3/FLAC/WAV 解码。

## 特性

| 功能 | 说明 |
|------|------|
| **格式支持** | MP3 (minimp3), FLAC (dr_flac), WAV (dr_wav) |
| **双模式** | 整段解码 + 流式解码 (拉取模型) |
| **精确 Seek** | MP3 比特储备热身, 帧级精确定位 |
| **DSP 效果** | 增益、淡入淡出、限幅器、归一化 |
| **流式管线** | 无锁环形缓冲区, 解码/播放线程分离 |
| **跨平台输出** | WASAPI / CoreAudio / PulseAudio+ALSA |
| **许可证** | MIT (第三方库为 CC0/PD) |

## 项目结构

```
core_cpp/
├── include/
│   ├── audio_core.h              # 公共 API 接口
│   ├── third_party/              # 第三方单头文件库
│   │   ├── README.md             # 下载说明
│   │   ├── minimp3_ex.h          # MP3 解码 (CC0)
│   │   ├── dr_flac.h             # FLAC 解码 (PD)
│   │   └── dr_wav.h              # WAV 读写 (PD)
│   └── core/                     # 原有核心代码
├── src/
│   ├── audio_core.cpp            # 解码器 + DSP 实现
│   ├── audio_pipeline.cpp        # 环形缓冲区 + 流式管线
│   └── audio_output.cpp          # 跨平台音频输出
├── examples/
│   └── audio_test.cpp            # 使用示例
├── CMakeLists.txt                # 构建配置
└── README.md                     # 本文件
```

## 快速开始

### 1. 准备依赖库

```bash
cd core_cpp/include/third_party/

# 方式A: 手动下载
curl -L -o minimp3_ex.h https://raw.githubusercontent.com/lieff/minimp3/master/minimp3_ex.h
curl -L -o dr_flac.h    https://raw.githubusercontent.com/mackron/dr_libs/master/dr_flac.h
curl -L -o dr_wav.h     https://raw.githubusercontent.com/mackron/dr_libs/master/dr_wav.h

# 方式B: 使用CMake自动下载 (构建时)
cmake -DAUDIOCORE_DOWNLOAD_DEPS=ON ..
```

### 2. 构建

```bash
mkdir build && cd build

# 基础构建
cmake ..

# 或启用自动下载依赖 + 测试
cmake -DAUDIOCORE_DOWNLOAD_DEPS=ON -DENABLE_TESTS=ON ..

# 编译
make -j4
```

### 3. 使用示例

#### 整段解码

```c
#include "audio_core.h"

AudioBuffer buffer;
audio_decode_file("music.mp3", &buffer);

// 处理PCM数据...
printf("%llu frames, %u Hz, %u ch\n", 
       buffer.frame_count, buffer.sample_rate, buffer.channels);

audio_buffer_normalize(&buffer, -1.0); // 归一化到-1dBFS

// 用完释放
audio_buffer_free(&buffer);
```

#### 流式播放

```c
AudioDecoder* dec = NULL;
audio_decoder_open("song.flac", &dec);

// 创建效果链
EffectChain* chain = NULL;
audio_chain_create(&chain);
AudioEffect* gain = NULL;
audio_effect_gain_create(-3.0, &gain);  // -3dB增益
audio_chain_add(chain, gain);

// 创建播放管线
StreamPipeline* pipe = NULL;
pipeline_create(dec, chain, 4096, 2.0, &pipe);

// 初始化音频设备
AudioOutput* output = NULL;
uint32_t sr = pipeline_get_info(pipe)->sample_rate;
audio_output_create(sr, 2, &output);

// 填充回调: 从管线拉取数据
uint64_t fill_cb(void* ctx, float* buf, uint64_t frames) {
    return pipeline_pull(pipe, buf, frames);
}

// 开始播放
audio_output_start(output, fill_cb, pipe);

// 解码循环
while (!pipeline_finished(pipe)) {
    pipeline_pump(pipe);
    usleep(5000);  // 5ms间隔
}

// 清理
audio_output_stop(output);
pipeline_close(pipe);
audio_effect_close(gain);
audio_chain_close(chain);
```

#### 精确 Seek

```c
AudioDecoder* dec = NULL;
audio_decoder_open("music.mp3", &dec);

AudioInfo info;
audio_decoder_get_info(dec, &info);

// 跳转到30秒位置
uint64_t target_frame = info.sample_rate * 30;
audio_decoder_seek(dec, target_frame);

// 从30秒处开始读取
float samples[4096];
audio_decoder_read(dec, samples, 1024);  // 返回的是30秒处的数据

audio_decoder_close(dec);
```

## API 参考

### 核心类型

- `AudioDecoder` - 音频解码器 (支持MP3/FLAC/WAV)
- `AudioBuffer` - PCM数据缓冲区 (交错float [-1,1])
- `AudioInfo` - 音频信息 (采样率/声道/时长)
- `EffectChain` - DSP效果链容器
- `StreamPipeline` - 流式播放管线
- `RingBuffer` - 无锁环形缓冲区
- `AudioOutput` - 跨平台音频输出

### 错误码

| 值 | 宏 | 说明 |
|----|-----|------|
| 0 | AUDIO_OK | 成功 |
| -2 | AUDIO_ERR_INVALID_PARAM | 参数无效 |
| -4 | AUDIO_ERR_UNSUPPORTED | 不支持的格式 |
| -5 | AUDIO_ERR_DECODE | 解码失败 |
| -6 | AUDIO_ERR_SEEK | Seek失败 |
| -7 | AUDIO_ERR_NO_MEMORY | 内存不足 |

### 平台支持

| 平台 | 输出后端 | 系统要求 |
|------|----------|----------|
| Windows | WASAPI | Vista+, ole32.dll |
| macOS | CoreAudio | macOS 10.6+ |
| Linux | PulseAudio > ALSA | libpulse / libasound |

## 设计要点

### MP3 精确 Seek

MP3 的帧不是完全独立的，因为存在**比特储备 (bit reservoir)** 机制。一帧的数据可能引用前面几帧的比特。

解决方案：
1. Seek 时向前多解约 2 个 MP3 帧（2304 样本）作为热身区间
2. 让解码器内部状态收敛到正确值后，再从目标位置开始输出
3. 避免直接跳转导致的头几十毫秒错误数据

### 线程安全设计

- **环形缓冲区**: 使用原子操作的无锁队列
  - 生产者 (解码线程): `ring_buffer_write()`
  - 消费者 (播放回调): `ring_buffer_read()`
  
- **增益效果**: 使用 `std::atomic<float>` 存储，可实时调整音量

### Seek 时的状态重置

当用户拖动进度条时，需要按顺序执行：

1. 暂停泵送 (`pipeline_pump` 不再写入)
2. 清空环形缓冲区 (丢弃残留的旧位置数据)
3. Seek 解码器到目标位置
4. 重置所有效果的内部状态 (淡入淡出包络等)
5. 取消暂停，恢复泵送

## 许可证

本项目采用 **MIT** 许可证。

第三方依赖:
- [minimp3](https://github.com/lieff/minimp3) - **CC0** (Public Domain)
- [dr_libs](https://github.com/mackron/dr_libs) (dr_flac, dr_wav) - **Public Domain / MIT-0**
