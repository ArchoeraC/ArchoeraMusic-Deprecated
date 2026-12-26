# 构建指南

## 项目结构

```
ArchoeraMusic/
├── flutter_frontend/     # Flutter 前端
├── nodejs_api/           # Node.js 后端（IPC 通信）
├── core_cpp/             # C++ 音频核心（FFmpeg 音频解码）
├── rust_downloader/      # Rust 下载模块（可选）
└── docs/                 # 文档
```

## 快速开始

### 1. 环境要求

| 工具 | 版本 | 用途 |
|------|------|------|
| Node.js | 18+ | 后端 API |
| npm | 9+ | 包管理 |
| Flutter | 3.22+ | 前端 UI |
| CMake | 3.15+ | C++ 构建（音频解码） |
| Rust | 1.78+ | 下载模块（可选） |
| **FFmpeg** | 4.2+ | **音频解码（必需）** |

### 2. 安装依赖

#### Linux (Ubuntu/Debian)

```bash
# 安装系统依赖
sudo apt update
sudo apt install -y \
    build-essential cmake pkg-config yasm nasm \
    libavformat-dev libavcodec-dev libavutil-dev libswresample-dev

# 或使用自动安装脚本：
./build.sh install-ffmpeg
```

#### macOS

```bash
# 使用 Homebrew
brew install cmake ffmpeg pkg-config
```

#### Windows (MSYS2/Git Bash)

```bash
# 使用 MSYS2 或 vcpkg 安装 FFmpeg
pacman -S mingw-w64-x86_64-ffmpeg
```

#### Node.js 后端 & Flutter 前端

```bash
# Node.js 后端
cd nodejs_api
pnpm install

# Flutter 前端
cd ../flutter_frontend
flutter pub get
```

### 3. 编译后端

```bash
cd nodejs_api
npx tsc
```

### 4. 测试 IPC 通信

```bash
cd nodejs_api
node test-ipc.js
```

预期输出：
```
🎵 Archoera Music IPC 测试

✅ 后端启动成功，开始测试...

🔍 发送请求：netease.search
📋 测试：网易云搜索 - 周杰伦
   状态：✅ 成功
   结果：找到 5 首歌曲
   第一首：告白气球 - 周杰伦

🔍 发送请求：kugou.search
📋 测试：酷狗搜索 - 陈奕迅
   状态：✅ 成功
   结果：找到 5 首歌曲

🔍 发送请求：kuwo.search
📋 测试：酷我搜索 - 林俊杰
   状态：✅ 成功

🎉 所有测试完成！
```

### 5. 运行 Flutter 前端

```bash
cd flutter_frontend
flutter run -d windows  # 或 linux、macos
```

## 打包发布

### Windows

```powershell
# 1. 编译后端
cd nodejs_api
npx tsc

# 2. 编译 Flutter
cd ../flutter_frontend
flutter build windows --release

# 3. 复制后端文件
$releaseDir = "build/windows/runner/Release"
Copy-Item -Recurse ../nodejs_api/dist $releaseDir/api
Copy-Item -Recurse ../nodejs_api/node_modules $releaseDir/api/node_modules

# 4. 创建启动脚本
@"
@echo off
cd api
start "" node dist/index.js
cd ..
start "" flutter_frontend.exe
"@ | Out-File -FilePath "$releaseDir/start.bat" -Encoding ASCII

# 5. 测试运行
cd $releaseDir
.\start.bat
```

### Linux

```bash
# 1. 编译后端
cd nodejs_api
npx tsc

# 2. 编译 Flutter
cd ../flutter_frontend
flutter build linux --release

# 3. 复制文件
RELEASE_DIR="build/linux/x64/release/bundle"
cp -r ../nodejs_api/dist $RELEASE_DIR/api
cp -r ../nodejs_api/node_modules $RELEASE_DIR/api/node_modules

# 4. 创建启动脚本
cat > $RELEASE_DIR/start.sh <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/api"
node dist/index.js &
cd ..
./my_app
EOF
chmod +x $RELEASE_DIR/start.sh

# 5. 打包为 .tar.gz
cd $RELEASE_DIR
tar -czvf ../../../../archoera-music-linux-x64.tar.gz .
```

## 通信协议

### IPC 请求格式

```json
{"id": 1, "method": "netease.search", "params": ["周杰伦", "song", 20, 0]}
```

### IPC 响应格式

```json
{"id": 1, "success": true, "data": {"songs": [...], "total": 100}}
```

或错误：

```json
{"id": 1, "success": false, "error": "错误信息"}
```

## 支持的 API

### 网易云音乐

- `netease.search(query, type, limit, offset)` - 搜索
- `netease.getSongUrl(id, quality)` - 获取播放 URL
- `netease.getLyric(id)` - 获取歌词

### 酷狗音乐

- `kugou.search(query, type, limit, page)` - 搜索
- `kugou.getSongUrl(hash, quality)` - 获取播放 URL
- `kugou.getLyric(hash, albumId)` - 获取歌词

### 酷我音乐

- `kuwo.search(query, type, limit, offset)` - 搜索
- `kuwo.getSongUrl(id, quality)` - 获取播放 URL
- `kuwo.getLyric(id)` - 获取歌词

## 调试技巧

### 查看后端日志

在 Flutter 中：

```dart
ipcService._backendProcess!.stderr.transform(utf8.decoder).listen((data) {
  print('[Backend] $data');
});
```

### 手动测试 IPC

```bash
cd nodejs_api
node dist/index.js
```

然后输入：

```json
{"id": 1, "method": "netease.search", "params": ["周杰伦", "song", 5, 0]}
```

查看响应：

```json
{"id":1,"success":true,"data":{"songs":[...],"total":100}}
```

## 常见问题

### Q: 后端启动失败？
A: 检查 `node` 是否在 PATH 中，确保 `dist/index.js` 文件存在。

### Q: 请求超时？
A: 检查网络连接（需要访问第三方 API），或增加超时时间。

### Q: 打包后找不到后端？
A: 确保将 `nodejs_api/dist` 和 `node_modules` 复制到 Flutter 发布目录。

### Q: 酷我音乐搜索返回空结果？
A: 酷我 API 可能暂时不可用，代码已做错误处理返回空数组。

## 下一步

1. 阅读 [`IPC_GUIDE.md`](./IPC_GUIDE.md) 了解详细的 IPC 通信实现
2. 查看 Flutter 示例代码：`flutter_frontend/lib/services/ipc_service.dart`
3. 运行测试脚本：`nodejs_api/test-ipc.js`

---

## FFmpeg 音频解码集成（核心功能）

### 为什么选择 FFmpeg？

FFmpeg 是业界标准的音视频处理库，提供：
- **广泛的格式支持**：MP3, AAC, FLAC, OGG, WAV, M4A 等
- **高性能**：C/C++ 实现，支持 SIMD 优化
- **跨平台**：Linux, macOS, Windows 全平台支持
- **成熟稳定**：被 VLC、YouTube 等广泛使用

### 架构设计

```
┌─────────────────────────────┐
│      Flutter Frontend       │
│   (UI + Playback Controls)  │
└───────────┬─────────────────┘
            │ FFI / IPC
            ▼
┌─────────────────────────────┐
│      C++ Audio Core         │
│  (FFmpeg Decoder Wrapper)   │
│  - audio_decoder.cpp        │
│  - libavformat/avcodec      │
│  - libswresample (重采样)    │
└─────────────────────────────┘
            │
            ▼
┌─────────────────────────────┐
│     Audio Output Device     │
│  (ALSA/PulseAudio/CoreAudio)│
└─────────────────────────────┘
```

### 核心组件说明

#### 1. `AudioDecoder` 接口 (`core_cpp/include/core/audio_decoder.h`)

```cpp
class AudioDecoder {
public:
    virtual bool open(const std::string& path) = 0;      // 打开音频文件
    virtual void close() = 0;                             // 关闭文件
    virtual AudioFormat getFormat() const = 0;            // 获取格式信息
    virtual int64_t getDuration() const = 0;              // 获取时长(ms)
    virtual bool decodeFrame(AudioFrame& frame) = 0;      // 解码一帧
    virtual bool seek(int64_t timestamp) = 0;             // 定位(ms)
    
    static AudioDecoder* create(const std::string& path); // 工厂方法
};
```

#### 2. `FFmpegAudioDecoder` 实现 (`core_cpp/src/core/audio_decoder.cpp`)

完整实现了基于 FFmpeg 的音频解码器：
- ✅ 支持所有 FFmpeg 支持的音频格式
- ✅ 自动重采样为 S16 立体声输出
- ✅ 精确的 seek 功能（毫秒级）
- ✅ 内存安全（RAII 管理）

#### 3. 输出格式标准化

无论输入格式如何，统一输出为：
- **Sample Format**: S16 (16-bit signed integer)
- **Channels**: Stereo (立体声)
- **Sample Rate**: 与输入相同（或可配置）

### 编译选项

#### 启用 FFmpeg（默认）

```bash
# 使用构建脚本
./build.sh build:cpp

# 或手动 CMake
cd core_cpp && mkdir build && cd build
cmake .. -DUSE_FFMPEG=ON -DCMAKE_BUILD_TYPE=Release
cmake --build . --parallel
```

#### 禁用 FFmpeg（仅编译骨架）

```bash
USE_FFMPEG=false ./build.sh build:cpp

# 或手动 CMake
cmake .. -DUSE_FFMPEG=OFF
```

### FFmpeg 版本要求

| 库 | 最低版本 | 用途 |
|-----|---------|------|
| libavformat | >= 58.0 | 容器格式解析 |
| libavcodec | >= 58.0 | 编解码器 |
| libavutil | >= 56.0 | 工具函数 |
| libswresample | >= 3.0 | 音频重采样 |

> 对应 FFmpeg 版本：4.2+ (Ubuntu 20.04+ 默认满足)

### 平台特定安装

#### Ubuntu/Debian (推荐)

```bash
# 快速安装（自动检测发行版）
./scripts/install-ffmpeg-linux.sh

# 手动安装
sudo apt install -y \
    build-essential cmake pkg-config \
    libavformat-dev libavcodec-dev \
    libavutil-dev libswresample-dev \
    yasm nasm
```

#### Fedora/RHEL/CentOS

```bash
sudo dnf install -y \
    gcc-c++ cmake pkgconfig ffmpeg-devel
```

#### Arch Linux/Manjaro

```bash
sudo pacman -S --noconfirm \
    base-devel cmake ffmpeg
```

#### macOS (Homebrew)

```bash
brew install cmake ffmpeg pkg-config
```

#### Windows

**方案 A: MSYS2**
```bash
pacman -S mingw-w64-x86_64-toolchain mingw-w64-x86_64-cmake \
          mingw-w64-x86_64-ffmpeg
```

**方案 B: vcpkg**
```bash
vcpkg install ffmpeg:x64-windows
```

### 验证安装

```bash
# 检查 FFmpeg 库是否正确安装
pkg-config --modversion libavformat
pkg-config --modversion libavcodec

# 预期输出类似:
# 58.x
# 58.x

# 运行测试（如果有）
cd core_cpp/build && ctest
```

### 常见问题

#### Q: CMake 找不到 FFmpeg？

**A:** 确保 pkg-config 可以找到：

```bash
# 检查 pkg-config 是否能找到
pkg-config --cflags --libs libavformat libavcodec libavutil libswresample

# 如果失败，检查 PKG_CONFIG_PATH
export PKG_CONFIG_PATH=/usr/local/lib/pkgconfig:$PKG_CONFIG_PATH
```

#### Q: 编译时出现 undefined reference 错误？

**A:** 可能缺少链接库。在 Linux 上确保链接了 `pthread` 和 `dl`：

```bash
# CMakeLists.txt 已自动处理，但如果手动链接：
g++ ... -lavformat -lavcodec -lavutil -lswresample -lpthread -ldl
```

#### Q: 想从源码编译 FFmpeg 以获得最新特性？

**A:**

```bash
git clone https://git.ffmpeg.org/ffmpeg.git
cd ffmpeg
./configure --enable-gpl --enable-libx264 --enable-shared
make -j$(nproc)
sudo make install
sudo ldconfig
```

### 性能优化建议

1. **启用编译优化**
   ```bash
   cmake .. -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_FLAGS="-O3 -march=native"
   ```

2. **使用静态链接 FFmpeg**（减少依赖）
   ```bash
   # 在 CMake 中添加
   set(FFMPEG_STATIC ON)
   ```

3. **并行编译**
   ```bash
   # 构建脚本已自动使用多核
   cmake --build . --parallel $(nproc)
   ```

### 下一步集成计划

1. ✅ 完成 FFmpeg 解码器基础实现
2. ⏳ 实现音频播放接口（对接 ALSA/PulseAudio/WASAPI）
3. ⏳ 创建 Flutter FFI 绑定
4. ⏳ 添加实时音效处理（均衡器、混响等）
5. ⏳ 实现流媒体播放支持

---

## 更新日志

### v1.1.0 (2024-01)
- 新增 FFmpeg 音频解码集成
- 完善 Linux 构建脚本
- 添加自动 FFmpeg 安装工具

### v1.0.0 (初始版本)
- Node.js API 后端
- Flutter UI 框架
- Rust 下载模块（基础）
