# ArchoeraMusic Flutter UI 设计指南

## 设计参考

基于 **SPlayer-dev** 和 **SPlayer-Next-dev** 的设计理念，采用现代化、简洁的音乐播放器 UI 风格。

## 设计原则

### 1. 简洁现代
- 使用扁平化设计
- 圆角卡片布局
- 柔和的阴影效果
- 清晰的层次结构

### 2. 响应式布局
- 支持多种屏幕尺寸（桌面、平板、手机）
- 自适应网格布局
- 弹性组件（Flex）

### 3. 流畅动画
- 页面切换动画
- 卡片悬停效果
- 播放状态过渡
- 歌词滚动动画

## 颜色方案

### 主色调

```dart
// 主题色（参考 SPlayer）
primary: Color(0xFF4169E1),      // 宝蓝色
secondary: Color(0xFF1DB954),    //  Spotify 绿（可选）

// 背景色
background: Color(0xFF1A1A1A),   // 深色背景
surface: Color(0xFF2D2D2D),      // 卡片背景

// 文字颜色
onBackground: Color(0xFFFFFFFF), // 白色文字
onSurface: Color(0xFFE0E0E0),    // 浅灰色文字
textSecondary: Color(0xFF9E9E9E), // 次要文字
```

### 深色模式支持

使用 Flutter 的 `ThemeData` 明暗主题切换：

```dart
ThemeData(
  brightness: Brightness.dark,
  primaryColor: Color(0xFF4169E1),
  scaffoldBackgroundColor: Color(0xFF1A1A1A),
  cardColor: Color(0xFF2D2D2D),
  // ...
)
```

## 核心页面设计

### 1. 首页（Home）

**布局结构：**

```
┌─────────────────────────────────────┐
│  顶部搜索栏                          │
├─────────────────────────────────────┤
│  每日推荐  │  我喜欢的音乐           │
│  (卡片)    │  (卡片)                 │
├─────────────────────────────────────┤
│  推荐歌单                            │
│  ┌────┐ ┌────┐ ┌────┐ ┌────┐      │
│  │封面│ │封面│ │封面│ │封面│      │
│  └────┘ └────┘ └────┘ └────┘      │
├─────────────────────────────────────┤
│  热门歌手                            │
│  ┌────┐ ┌────┐ ┌────┐ ┌────┐      │
│  │头像│ │头像│ │头像│ │头像│      │
│  └────┘ └────┘ └────┘ └────┘      │
└─────────────────────────────────────┘
```

**关键组件：**
- `SearchBar` - 顶部搜索
- `Card` - 推荐卡片
- `GridView` - 网格布局
- `ListView` - 列表滚动

### 2. 播放器（Player）

**底部迷你播放器：**

```
┌─────────────────────────────────────┐
│  [封面] 歌曲名 - 歌手     [播放控制] │
│          专辑名                     │
├─────────────────────────────────────┤
│  [进度条 ████████████░░░░]          │
└─────────────────────────────────────┘
```

**全屏播放器：**

```
┌─────────────────────────────────────┐
│  [返回]              [更多操作]      │
│                                     │
│         ┌─────────────┐            │
│         │   专辑封面   │            │
│         │  (可旋转)    │            │
│         └─────────────┘            │
│                                     │
│         歌曲名                       │
│         歌手名                       │
│                                     │
│  [喜欢] [上一首] [播放/暂停]        │
│         [下一首] [列表]             │
│                                     │
│  [进度条 ████████████░░░░]          │
│  0:00          3:45                 │
│                                     │
│  [歌词区域 - 可滚动]                │
│  ...                               │
│  当前歌词（高亮）                   │
│  ...                               │
│                                     │
│  [倍速] [音效] [下载] [评论]        │
└─────────────────────────────────────┘
```

**关键组件：**
- `RotatedBox` - 封面旋转
- `Slider` - 进度条
- `ListView.builder` - 歌词滚动
- `IconButton` - 控制按钮

### 3. 搜索页面（Search）

```
┌─────────────────────────────────────┐
│  [搜索框：输入关键词...]  [搜索]    │
├─────────────────────────────────────┤
│  热门搜索：周杰伦  陈奕迅  林俊杰   │
├─────────────────────────────────────┤
│  分类标签                           │
│  [歌曲] [专辑] [歌手] [歌单]        │
├─────────────────────────────────────┤
│  搜索结果列表                       │
│  ┌─────────────────────────────┐   │
│  │ [封面] 歌曲名 - 歌手        │   │
│  │        专辑名    时长       │   │
│  ├─────────────────────────────┤   │
│  │ [封面] 歌曲名 - 歌手        │   │
│  │        专辑名    时长       │   │
│  └─────────────────────────────┘   │
└─────────────────────────────────────┘
```

### 4. 歌单详情（Playlist）

```
┌─────────────────────────────────────┐
│  [返回]  歌单名称        [更多操作]  │
├─────────────────────────────────────┤
│  ┌────────┐  创建者：用户名         │
│  │ 封面   │  标签：流行 · 华语      │
│  │        │  歌曲数：100 · 播放量   │
│  └────────┘  [播放全部] [收藏]      │
├─────────────────────────────────────┤
│  歌曲列表                           │
│  #   标题          专辑     时长    │
│  1   歌曲名        专辑名   3:45   │
│  2   歌曲名        专辑名   4:20   │
│  ...                               │
└─────────────────────────────────────┘
```

### 5. 侧边栏导航（Navigation Drawer）

```
┌─────────────────────┐
│  Archoera Music     │
│  [用户头像] 用户名  │
├─────────────────────┤
│  🏠 首页            │
│  🔍 发现            │
│  📁 本地音乐        │
│  ❤️ 我喜欢的音乐   │
│  📻 电台             │
│  ⬇️ 下载管理        │
├─────────────────────┤
│  ⚙️ 设置            │
│  ℹ️ 关于            │
└─────────────────────┘
```

## 组件设计规范

### 1. 歌曲卡片（SongCard）

```dart
class SongCard extends StatelessWidget {
  final Song song;
  final double height;
  final bool hiddenCover;
  
  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          // 封面
          if (!hiddenCover)
            ClipRRect(
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(8),
                bottomLeft: Radius.circular(8),
              ),
              child: CachedNetworkImage(
                imageUrl: song.cover,
                width: height,
                height: height,
                fit: BoxFit.cover,
              ),
            ),
          // 信息
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(song.title, style: TextStyle(fontSize: 16)),
                  SizedBox(height: 4),
                  Text(song.artist, style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

### 2. 封面列表（CoverGrid）

```dart
class CoverGrid extends StatelessWidget {
  final List<Cover> covers;
  final String type; // playlist, album, artist
  
  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
        childAspectRatio: 0.8,
      ),
      itemCount: covers.length,
      itemBuilder: (context, index) {
        return CoverCard(
          cover: covers[index],
          type: type,
        );
      },
    );
  }
}
```

### 3. 播放控制条（PlayControlBar）

```dart
class PlayControlBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      child: Column(
        children: [
          // 进度条
          SliderTheme(
            data: SliderThemeData.of(context).copyWith(
              trackHeight: 4,
              thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: currentPosition,
              max: duration.inSeconds.toDouble(),
              onChanged: (value) {
                seekTo(Duration(seconds: value.toInt()));
              },
            ),
          ),
          // 控制按钮
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(icon: Icon(Icons.shuffle), onPressed: toggleShuffle),
              IconButton(icon: Icon(Icons.skip_previous), onPressed: playPrevious),
              IconButton(
                icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                iconSize: 40,
                onPressed: togglePlay,
              ),
              IconButton(icon: Icon(Icons.skip_next), onPressed: playNext),
              IconButton(icon: Icon(Icons.repeat), onPressed: toggleRepeat),
            ],
          ),
        ],
      ),
    );
  }
}
```

## 动画效果

### 1. 页面切换动画

```dart
PageRouteBuilder(
  pageBuilder: (context, animation, secondaryAnimation) => NewPage(),
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, 0.1),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  },
);
```

### 2. 卡片悬停效果

```dart
MouseRegion(
  onEnter: (_) => setState(() => _isHovered = true),
  onExit: (_) => setState(() => _isHovered = false),
  child: AnimatedContainer(
    duration: Duration(milliseconds: 200),
    transform: Matrix4.identity()
      ..scale(_isHovered ? 1.05 : 1.0),
    child: Card(...),
  ),
);
```

### 3. 歌词滚动动画

```dart
AnimatedList(
  itemBuilder: (context, index, animation) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: Offset(0, 0.5),
        end: Offset.zero,
      ).animate(animation),
      child: LyricLine(...),
    );
  },
);
```

## 响应式设计

### 屏幕尺寸断点

```dart
enum ScreenSize {
  phone,    // < 600
  tablet,   // 600 - 1024
  desktop,  // > 1024
}

ScreenSize getScreenSize(BuildContext context) {
  final width = MediaQuery.of(context).size.width;
  if (width < 600) return ScreenSize.phone;
  if (width < 1024) return ScreenSize.tablet;
  return ScreenSize.desktop;
}
```

### 自适应布局

```dart
LayoutBuilder(
  builder: (context, constraints) {
    if (constraints.maxWidth < 600) {
      // 手机端：单列
      return ListView(...);
    } else if (constraints.maxWidth < 1024) {
      // 平板端：双列
      return GridView(...crossAxisCount: 2...);
    } else {
      // 桌面端：四列
      return GridView(...crossAxisCount: 4...);
    }
  },
);
```

## 图标使用

参考 SPlayer 的图标方案，使用 SVG 图标：

```dart
// 使用 flutter_svg 包
SvgPicture.asset(
  'assets/icons/play.svg',
  width: 24,
  height: 24,
  color: Colors.white,
);
```

## 字体排印

```dart
// 标题
Text(
  '歌曲名',
  style: TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.bold,
    height: 1.3,
  ),
)

// 正文
Text(
  '歌手名',
  style: TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.normal,
    height: 1.5,
    color: Colors.grey[400],
  ),
)

// 次要信息
Text(
  '时长',
  style: TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: Colors.grey[600],
  ),
)
```

## 实现建议

### 1. 状态管理

使用 **Provider** 或 **Riverpod**：

```dart
class PlayerProvider extends ChangeNotifier {
  Song? _currentSong;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  
  // Getters
  Song? get currentSong => _currentSong;
  bool get isPlaying => _isPlaying;
  
  // Methods
  void play(Song song) { ... }
  void pause() { ... }
  void seek(Duration position) { ... }
}
```

### 2. 图片缓存

使用 `cached_network_image`：

```dart
CachedNetworkImage(
  imageUrl: song.cover,
  placeholder: (context, url) => CircularProgressIndicator(),
  errorWidget: (context, url, error) => Icon(Icons.error),
)
```

### 3. 列表性能

使用 `ListView.builder` 和 `GridView.builder`：

```dart
ListView.builder(
  itemCount: songs.length,
  itemBuilder: (context, index) {
    final song = songs[index];
    return SongTile(song: song);
  },
);
```

## 下一步

1. 创建基础主题配置（`lib/theme/`）
2. 实现通用组件（`lib/components/`）
3. 构建主要页面（`lib/pages/`）
4. 集成 IPC 服务（`lib/services/ipc_service.dart`）
5. 添加动画和过渡效果

## 参考资源

- [SPlayer-dev UI 组件](file:///e:/Admin/Documents/MusicPlayer/SPlayer-dev/src/components/)
- [SPlayer-dev 页面布局](file:///e:/Admin/Documents/MusicPlayer/SPlayer-dev/src/views/)
- [Naive UI 组件库](https://www.naiveui.com/)（参考设计理念）
- [Flutter Material Design](https://material.io/design)
