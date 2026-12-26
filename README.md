<p align="center">
  <img src="icons/256x256@2x.png" width="128" height="128" alt="Archoera Music">
</p>

# Archoera Music（已归档 / Deprecated）

> **这是 Archoera Music 的早期版本（v1.1.0，2026-06），已被废弃，仅作为历史存档与 UI 致敬参考保留。**
>
> 现役版本请见 **[ArchoeraMvsync](https://github.com/ArchoeraC/ArchoeraMvsync)**。

<p align="center">
  <img src="screenshot.png" width="720" alt="Archoera Music 旧版界面（Linux 构建）">
</p>

<p align="center">
  <em>旧版界面在 Linux 上重新构建并运行后的截图（Flutter 3.50.3，2026-12-26）</em>
</p>

---

## 这是什么

Archoera Music 是 ArchoeraMvsync 的前身，一个实验性的混合架构音乐播放器：

- **Flutter** 前端（Material 3，暗色主题 + 皇家蓝主色，`flutter_bloc` 状态管理）
- **C++** 音频核心 `core_cpp`（AudioCore，非 FFmpeg 解码框架，支持 MP3/FLAC/WAV）
- **Node.js / TypeScript** 后端 API（网易云、酷狗、酷我 搜索 / 歌词 / 播放链接）
- **Rust** 下载器（异步下载与队列管理）
- **FFmpeg** 静态构建脚本（[BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds)）

项目在 2026-06-13 后停止开发，代码中大部分功能（搜索、在线播放、下载）因上游接口变更已不可用，
但 **Flutter 图形界面可以正常构建与运行**，因此保留下来作为早期框架与 UI 的参考。

## 归档状态

- 本仓库为 **只读归档**，不再接受 Issue / PR，也不再进行功能更新。
- 依赖版本停留在旧 Flutter 3.x 时代；已在 **Flutter 3.50.3 / Dart 3.14.3** 上验证可重新解析依赖并构建 Linux 桌面端。
- 仓库仅保留**源码、脚本、文档与少量设计素材**；构建产物（`build/`、`buildx/`、`.dart_tool/`、`.pub-cache/`、`node_modules/`、`target/`）未入库，可通过下述步骤重新生成。

## 目录结构

```
ArchoeraMusic/
├── flutter_frontend/     # Flutter 前端（lib/ 为全部 UI 与状态代码）
│   ├── lib/
│   │   ├── theme/        # AppTheme：皇家蓝 + Spotify 绿，暗色 surface #0F1117
│   │   ├── widgets/      # cover_card / empty_state / lyric_view / song_tile / play_control_bar
│   │   ├── pages/        # main_layout / search_page / settings_page / full_player_page / login_page
│   │   ├── blocs/        # player / search / settings（flutter_bloc）
│   │   ├── core/         # ipc_service / audio_backend* / lyric_parser / login_service
│   │   └── models/       # song / album / artist / playlist / lyric
│   ├── windows/          # 原 Windows runner
│   └── linux/            # 2026-12 补生成的 Linux runner（GTK）
├── core_cpp/             # C++ AudioCore 音频引擎（minimp3 / dr_flac / dr_wav）
├── nodejs_api/           # Node.js API 服务（Express，src/ 为 TypeScript 源码）
├── rust_downloader/      # Rust 下载模块（src/ 为源码）
├── FFmpeg/               # FFmpeg 静态构建脚本（BtbN 上游，MIT）
├── docs/                 # 构建 / 通信 / FFmpeg 集成 / UI 设计等文档
│   └── README-ORIGINAL.md # 归档前的原始 README
├── icons/                # 应用图标
├── build.py / build.sh / build.bat  # 旧版构建脚本
├── screenshot.png        # 旧版界面运行截图
├── 1781154275597.md      # 开发期对话记录：AudioCore 音频管线设计
└── 1781315918058.md      # 开发期对话记录：FFmpeg 跨平台集成
```

## 界面与致敬复用

旧版 UI 的视觉特征：

- 深色背景 `#0F1117`，卡片/次级 surface `#1E1F26`
- 主色 Royal Blue `#4169E1`，强调色 Spotify Green `#1DB954`
- 左侧 220px 可折叠侧边栏 + 64px 顶栏（标题 + API 状态徽章）
- 底部毛玻璃播放控制条（`ImageFilter.blur`）
- 全屏播放页、歌词滚动视图、歌曲行、封面卡片、空状态组件

以下文件基本不依赖旧状态层，适合直接引用或改写进 Mvsync 作为致敬：

| 文件 | 说明 |
|---|---|
| `flutter_frontend/lib/theme/app_theme.dart` | 完整配色与 ThemeData（明/暗） |
| `flutter_frontend/lib/widgets/cover_card.dart` | 封面卡片 |
| `flutter_frontend/lib/widgets/empty_state.dart` | 空状态占位 |
| `flutter_frontend/lib/widgets/lyric_view.dart` | 歌词滚动视图 |
| `flutter_frontend/lib/widgets/song_tile.dart` | 歌曲行（序号 / 封面 / 音质标签 / 收藏） |
| `flutter_frontend/lib/widgets/play_control_bar.dart` | 底部毛玻璃播放条 |
| `flutter_frontend/lib/pages/main_layout.dart` | 侧边栏 + 顶栏主框架 |
| `flutter_frontend/lib/pages/full_player_page.dart` | 全屏播放页 |

带 `PlayerCubit` / `IpcService` 依赖的组件需要替换状态层后再复用。

## 构建与运行（Linux 桌面）

环境：Flutter 3.50.3+、CMake、Ninja、Clang/GCC、GTK 3 开发库、libmpv（`mpv` 包）。

```bash
cd flutter_frontend

# 1. 重新解析依赖（旧 pubspec.lock 来自旧版 Flutter，可删掉重新生成）
flutter pub get

# 2. 构建 Linux release
flutter build linux --release

# 3. 运行
./build/linux/x64/release/bundle/archoera_music
```

界面依赖 `media_kit` 播放音频，首次启动会初始化 `MediaKit (FFmpeg)` 后端。
后端 API 为可选：缺失时 `IpcService` 会打印警告并继续启动，界面仍可正常显示。

### 可选：接入后端 API

```bash
cd nodejs_api
npm install
npm run build
# 将 dist/、package.json、node_modules/ 复制到
# flutter_frontend/build/linux/x64/release/bundle/api/
```

`IpcService` 会在 `bundle/api/` 中依次查找 `archoera-api`（SEA）、`archoera-api.mjs`、`dist/index.js`，
并使用系统 `node`（或同目录下的 `node` / `node.exe`）拉起服务，端口 `10721`。

> 注意：`nodejs_api/bundle/archoera-api.mjs` 为旧打包产物，在 Node.js 26 下会报
> `__dirname is not defined in ES module scope`（esbuild 打包 pino 时的 ESM 兼容问题），
> 请使用 `dist/index.js` 方式运行。

### 历史构建方式（Windows）

原项目使用 `build.py` / `build.sh` 统一构建 Windows 产物（Flutter + C++ + Rust + Node.js），
脚本与文档见 [`docs/BUILD.md`](docs/BUILD.md)。脚本面向旧版工具链，未在当前环境验证。

## 已知问题

- **在线功能不可用**：网易云、酷我搜索返回空；酷狗返回字段错位（`id: "undefined"`），属于旧版接口解析与上游变更不匹配。
- **`flutter_frontend/test/widget_test.dart` 编译报错**：`ArchoeraMusicApp` 后来新增了必填 `prefs` 参数，测试未同步；不影响构建与运行。
- **`pubspec.lock` 已按当前 Flutter 重新生成**；原始旧锁文件未保留。
- 大量 `withOpacity`、`Radio.groupValue` 等 Flutter 3.x 弃用提示（仅 info）。
- `flutter_frontend/linux/` 是 2026-12-26 为在 Linux 上验证而用 `flutter create --platforms=linux .` 补生成的 runner，非原始文件。

## 许可证

项目以 **AGPL-3.0** 发布，正文见 [LICENSE](LICENSE)。

第三方内容：

- `FFmpeg/`：来自 [BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds) 的构建脚本，MIT，见 `FFmpeg/LICENSE`。
- `core_cpp/include/third_party/`：minimp3（CC0）、dr_flac / dr_wav（Public Domain / MIT-0），见该目录 `README.md`。
- 其余依赖的许可证见各模块声明。

## 相关链接

- 现役项目：[ArchoeraC/ArchoeraMvsync](https://github.com/ArchoeraC/ArchoeraMvsync)
- UI Skill：[ArchoeraC/ArchoeraMusic-UI](https://github.com/ArchoeraC/ArchoeraMusic-UI)
- 原始 README：[docs/README-ORIGINAL.md](docs/README-ORIGINAL.md)
