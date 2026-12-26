# IPC 通信指南

## 概述

本项目使用 **stdin/stdout JSON 行协议** 进行 Flutter 前端与 Node.js 后端之间的通信，**无需暴露任何网络端口**，完全离线运行。

## 通信协议

### 请求格式（Flutter → Node.js）

```json
{"id": 1, "method": "netease.search", "params": ["周杰伦", "song", 20, 0]}
```

- `id`: 请求唯一标识（从 1 开始递增，0 保留为就绪信号）
- `method`: 方法名，格式为 `{provider}.{action}`
- `params`: 参数数组（可选）

### 响应格式（Node.js → Flutter）

```json
{"id": 1, "success": true, "data": {...}}
```

或错误响应：

```json
{"id": 1, "success": false, "error": "错误信息"}
```

## 支持的 API 方法

### 网易云音乐（netease）

| 方法 | 参数 | 描述 |
|------|------|------|
| `netease.search` | `query, type, limit, offset` | 搜索音乐 |
| `netease.getSongUrl` | `id, quality` | 获取歌曲播放 URL |
| `netease.getLyric` | `id` | 获取歌词 |

### 酷狗音乐（kugou）

| 方法 | 参数 | 描述 |
|------|------|------|
| `kugou.search` | `query, type, limit, page` | 搜索音乐 |
| `kugou.getSongUrl` | `hash, quality` | 获取歌曲播放 URL |
| `kugou.getLyric` | `hash, albumId` | 获取歌词 |

### 酷我音乐（kuwo）

| 方法 | 参数 | 描述 |
|------|------|------|
| `kuwo.search` | `query, type, limit, offset` | 搜索音乐 |
| `kuwo.getSongUrl` | `id, quality` | 获取歌曲播放 URL |
| `kuwo.getLyric` | `id` | 获取歌词 |

## Flutter 使用示例

### 1. 初始化服务

```dart
import 'package:archoera_music/services/ipc_service.dart';

final ipcService = IpcService();

// 在应用启动时启动后端
await ipcService.startBackend();
```

### 2. 搜索音乐

```dart
// 网易云搜索
final searchResult = await ipcService.neteaseSearch(
  query: '周杰伦',
  type: 'song',
  limit: 20,
);

print('找到 ${searchResult['songs'].length} 首歌曲');

// 酷狗搜索
final kugouResult = await ipcService.kugouSearch(
  query: '陈奕迅',
  limit: 30,
);
```

### 3. 获取播放 URL

```dart
final songId = searchResult['songs'][0]['id'];
final url = await ipcService.neteaseGetSongUrl(songId);
print('播放 URL: $url');
```

### 4. 获取歌词

```dart
final lyric = await ipcService.neteaseGetLyric(songId);
print('歌词：${lyric['lrc']}');
```

### 5. 应用退出时清理

```dart
@override
void dispose() {
  ipcService.stopBackend();
  super.dispose();
}
```

## 完整示例（Flutter 页面）

```dart
import 'package:flutter/material.dart';
import 'package:archoera_music/services/ipc_service.dart';

class MusicSearchPage extends StatefulWidget {
  @override
  _MusicSearchPageState createState() => _MusicSearchPageState();
}

class _MusicSearchPageState extends State<MusicSearchPage> {
  final ipcService = IpcService();
  final TextEditingController _controller = TextEditingController();
  List<dynamic> _songs = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initBackend();
  }

  Future<void> _initBackend() async {
    try {
      await ipcService.startBackend();
      print('后端启动成功');
    } catch (e) {
      print('后端启动失败：$e');
    }
  }

  Future<void> _search() async {
    if (_controller.text.isEmpty) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final result = await ipcService.neteaseSearch(
        query: _controller.text,
        type: 'song',
        limit: 20,
      );

      setState(() {
        _songs = result['songs'];
        _isLoading = false;
      });
    } catch (e) {
      print('搜索失败：$e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    ipcService.stopBackend();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('音乐搜索')),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      labelText: '搜索歌曲',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _isLoading ? null : _search,
                  child: Text('搜索'),
                ),
              ],
            ),
          ),
          if (_isLoading)
            CircularProgressIndicator()
          else
            Expanded(
              child: ListView.builder(
                itemCount: _songs.length,
                itemBuilder: (context, index) {
                  final song = _songs[index];
                  return ListTile(
                    title: Text(song['title']),
                    subtitle: Text(song['artist']),
                    onTap: () async {
                      final url = await ipcService.neteaseGetSongUrl(song['id']);
                      print('播放：$url');
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
```

## 打包部署

### 目录结构

```
ArchoeraMusic/
├─ flutter_frontend/        # Flutter 编译产物
│  └─ build/
│     └─ windows/
│        └─ runner/
│           └─ Release/
│              ├─ MyApp.exe
│              └─ api/       # 后端文件复制到这里
└─ nodejs_api/
   └─ dist/                 # 编译后的 Node.js 代码
      ├─ index.js
      ├─ ipc/
      ├─ services/
      └─ node_modules/      # 生产依赖
```

### 打包脚本（Windows）

```powershell
# 1. 编译 Node.js 后端
cd nodejs_api
npm run build

# 2. 编译 Flutter 前端
cd ../flutter_frontend
flutter build windows --release

# 3. 复制后端文件到发布目录
$releaseDir = "flutter_frontend/build/windows/runner/Release"
Copy-Item -Recurse nodejs_api/dist $releaseDir/api
Copy-Item nodejs_api/package.json $releaseDir/api/
Copy-Item -Recurse nodejs_api/node_modules $releaseDir/api/node_modules

# 4. （可选）创建安装包
```

### Linux 打包

```bash
# 1. 编译后端
cd nodejs_api
npm run build

# 2. 编译 Flutter
cd ../flutter_frontend
flutter build linux --release

# 3. 复制文件
RELEASE_DIR="build/linux/x64/release/bundle"
cp -r ../../nodejs_api/dist $RELEASE_DIR/api
cp -r ../../nodejs_api/node_modules $RELEASE_DIR/api/

# 4. 创建启动脚本
cat > $RELEASE_DIR/start.sh <<'EOF'
#!/bin/bash
cd "$(dirname "$0")/api"
node dist/index.js &
cd ..
./my_app
EOF
chmod +x $RELEASE_DIR/start.sh
```

## 调试技巧

### 1. 查看后端日志

在 Flutter 中监听 stderr：

```dart
ipcService._backendProcess!.stderr.transform(utf8.decoder).listen((data) {
  print('[Backend] $data');
});
```

### 2. 手动测试 IPC

在终端运行 Node.js 后端：

```bash
cd nodejs_api
node dist/index.js
```

然后输入 JSON 请求：

```
{"id": 1, "method": "netease.search", "params": ["周杰伦", "song", 5, 0]}
```

查看响应：

```
{"id":1,"success":true,"data":{"songs":[...],"total":100}}
```

### 3. 性能优化

- 使用请求缓存（避免重复搜索相同内容）
- 批量请求（一次性获取多首歌曲的 URL）
- 预加载歌词（在播放前获取）

## 常见问题

### Q: 后端启动失败？
A: 检查 `node` 是否在 PATH 中，确保 `dist/index.js` 文件存在。

### Q: 请求超时？
A: 检查网络连接（需要访问第三方 API），或增加超时时间。

### Q: 打包后找不到后端？
A: 确保将 `nodejs_api/dist` 和 `node_modules` 复制到 Flutter 发布目录。

## 安全说明

- 所有通信均在本地进行，不暴露网络端口
- 第三方 API 请求由 Node.js 后端发起，前端无需直接访问
- 敏感信息（如 API 密钥）存储在环境变量中，不打包进前端
