# Third-Party Audio Libraries

此目录存放音频解码所需的第三方单头文件库。所有库均为 **Public Domain / CC0** 许可证，零许可证负担。

## 必需文件

### 1. minimp3 (MP3 解码器)
- **来源**: https://github.com/lieff/minimp3
- **许可证**: CC0 (公共领域)
- **文件**: `minimp3_ex.h`
- **下载**:
  ```bash
  curl -L -o minimp3_ex.h https://raw.githubusercontent.com/lieff/minimp3/master/minimp3_ex.h
  ```

### 2. dr_flac (FLAC 解码器)
- **来源**: https://github.com/mackron/dr_libs
- **许可证**: Public Domain / MIT-0
- **文件**: `dr_flac.h`
- **下载**:
  ```bash
  curl -L -o dr_flac.h https://raw.githubusercontent.com/mackron/dr_libs/master/dr_flac.h
  ```

### 3. dr_wav (WAV 读写)
- **来源**: https://github.com/mackron/dr_libs  
- **许可证**: Public Domain / MIT-0
- **文件**: `dr_wav.h`
- **下载**:
  ```bash
  curl -L -o dr_wav.h https://raw.githubusercontent.com/mackron/dr_libs/master/dr_wav.h
  ```

## 快速下载脚本

```bash
# Linux/macOS
cd include/third_party/
curl -L -o minimp3_ex.h https://raw.githubusercontent.com/lieff/minimp3/master/minimp3_ex.h
curl -L -o dr_flac.h https://raw.githubusercontent.com/mackron/dr_libs/master/dr_flac.h
curl -L -o dr_wav.h https://raw.githubusercontent.com/mackron/dr_libs/master/dr_wav.h

# 或使用 PowerShell (Windows)
# Invoke-WebRequest -Uri "https://raw.githubusercontent.com/lieff/minimp3/master/minimp3_ex.h" -OutFile "minimp3_ex.h"
# Invoke-WebRequest -Uri "https://raw.githubusercontent.com/mackron/dr_libs/master/dr_flac.h" -OutFile "dr_flac.h"
# Invoke-WebRequest -Uri "https://raw.githubusercontent.com/mackron/dr_libs/master/dr_wav.h" -OutFile "dr_wav.h"
```

## 验证

确保三个文件都存在于本目录：
```
third_party/
├── minimp3_ex.h   (~80KB)
├── dr_flac.h      (~200KB)
└── dr_wav.h       (~50KB)
```
