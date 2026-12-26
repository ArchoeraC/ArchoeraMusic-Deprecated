# Flutter UI 实现总结

## 已完成的工作

### 1. 设计文档
✅ [`FLUTTER_UI_DESIGN.md`](file:///e:/Admin/Documents/MusicPlayer/ArchoeraMusic/docs/FLUTTER_UI_DESIGN.md) - 完整的 UI 设计指南
- 基于 SPlayer-dev 和 SPlayer-Next-dev 的设计理念
- 包含颜色方案、组件设计、页面布局、动画效果等

### 2. 基础组件
已创建以下 Flutter 组件（参考 SPlayer 设计）：

#### ✅ [`song_card.dart`](file:///e:/Admin/Documents/MusicPlayer/ArchoeraMusic/flutter_frontend/lib/components/song_card.dart)
**歌曲列表卡片组件**
- 显示歌曲封面、标题、歌手、时长
- 支持隐藏封面模式
- 悬停效果（桌面端）
- 点击响应

**使用示例：**
```dart
SongCard(
  song: {
    'title': '告白气球',
    'artist': '周杰伦',
    'album': '周杰伦的床边故事',
    'duration': 215,
    'cover': 'https://...',
  },
  height: 70,
  onTap: () {
    // 播放歌曲
  },
)
```

#### ✅ [`cover_card.dart`](file:///e:/Admin/Documents/MusicPlayer/ArchoeraMusic/flutter_frontend/lib/components/cover_card.dart)
**封面卡片组件（歌单/专辑/歌手）**
- 支持三种类型：playlist, album, artist
- 圆角封面图片
- 悬停播放按钮（桌面端）
- 标题和描述文字

**使用示例：**
```dart
CoverCard(
  cover: {
    'name': '每日推荐',
    'cover': 'https://...',
    'description': '根据你的音乐口味',
  },
  type: 'playlist',
  onTap: () {
    // 跳转到歌单详情
  },
)
```

#### ✅ [`play_control_bar.dart`](file:///e:/Admin/Documents/MusicPlayer/ArchoeraMusic/flutter_frontend/lib/components/play_control_bar.dart)
**底部播放控制条**
- 进度条（可拖动）
- 播放/暂停按钮
- 上一首/下一首
- 喜欢按钮
- 歌曲信息显示
- 点击打开全屏播放器

**使用示例：**
```dart
PlayControlBar(
  isPlaying: true,
  position: Duration(seconds: 120),
  duration: Duration(seconds: 240),
  onSeek: (duration) {
    // 跳转到指定位置
  },
  onPlayPause: () {
    // 切换播放状态
  },
  onPrevious: () {
    // 上一首
  },
  onNext: () {
    // 下一首
  },
  onOpenFullPlayer: () {
    // 打开全屏播放器
  },
)
```

### 3. 主题配置
✅ [`app_theme.dart`](file:///e:/Admin/Documents/MusicPlayer/ArchoeraMusic/flutter_frontend/lib/theme/app_theme.dart)
**完整的主题系统**
- 深色/浅色主题切换
- Material 3 设计风格
- 自定义颜色方案
- 统一的组件样式

**主题色：**
- 主色：`#4169E1`（宝蓝色，参考 SPlayer）
- 辅助色：`#1DB954`（Spotify 绿）
- 深色背景：`#1A1A1A`
- 深色卡片：`#2D2D2D`

## 待实现的页面

### 1. 首页（Home Page）
**参考 SPlayer 的 HomeOnline.vue**

```dart
class HomePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // 顶部搜索栏
          SliverToBoxAdapter(child: SearchBar()),
          
          // 推荐卡片
          SliverToBoxAdapter(
            child: Row(
              children: [
                SongListCard(title: '每日推荐'),
                SongListCard(title: '我喜欢的音乐'),
              ],
            ),
          ),
          
          // 推荐歌单
          SliverToBoxAdapter(child: SectionTitle('推荐歌单')),
          SliverGrid(
            delegate: SliverChildBuilderDelegate(...),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
            ),
          ),
          
          // 热门歌手
          SliverToBoxAdapter(child: SectionTitle('热门歌手')),
          SliverGrid(...),
        ],
      ),
      bottomNavigationBar: PlayControlBar(),
    );
  }
}
```

### 2. 搜索页面（Search Page）
**参考 SPlayer 的 SearchInp.vue 和 search/songs.vue**

```dart
class SearchPage extends StatefulWidget {
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  String _searchType = 'song'; // song, album, artist, playlist
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          decoration: InputDecoration(
            hintText: '搜索音乐...',
            prefixIcon: Icon(Icons.search),
          ),
          onSubmitted: (value) => _search(value),
        ),
        actions: [
          // 搜索类型切换
          ToggleButtons(
            children: ['歌曲', '专辑', '歌手', '歌单']
                .map((text) => Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text(text),
                    ))
                .toList(),
            isSelected: [_searchType == 'song', ...],
            onPressed: (index) {
              setState(() {
                _searchType = ['song', 'album', 'artist', 'playlist'][index];
              });
            },
          ),
        ],
      ),
      body: SearchResults(type: _searchType),
      bottomNavigationBar: PlayControlBar(),
    );
  }
}
```

### 3. 全屏播放器（Full Player）
**参考 SPlayer 的 FullPlayer.vue**

```dart
class FullPlayerPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.withOpacity(0.3),
              Colors.black,
            ],
          ),
        ),
        child: Column(
          children: [
            // 顶部导航
            AppBar(
              backgroundColor: Colors.transparent,
              leading: IconButton(
                icon: Icon(Icons.arrow_back),
                onPressed: () => Navigator.pop(context),
              ),
              actions: [IconButton(icon: Icon(Icons.more_vert), onPressed: () {})],
            ),
            
            // 主体内容
            Expanded(
              child: Column(
                children: [
                  // 专辑封面（可旋转）
                  RotatedBox(
                    quarterTurns: isPlaying ? 0 : 0,
                    child: AlbumCover(),
                  ),
                  
                  SizedBox(height: 32),
                  
                  // 歌曲信息
                  SongTitle(),
                  ArtistName(),
                  
                  SizedBox(height: 32),
                  
                  // 歌词区域
                  Expanded(child: LyricView()),
                  
                  // 控制按钮
                  PlayControls(),
                  
                  // 进度条
                  ProgressBar(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
```

### 4. 侧边栏导航（Navigation Drawer）
**参考 SPlayer 的 Sider.vue**

```dart
class AppDrawer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          // 用户信息
          UserAccountsDrawerHeader(
            accountName: Text('用户名'),
            accountEmail: Text('user@example.com'),
            currentAccountPicture: CircleAvatar(
              child: ClipOval(child: Image.network(avatarUrl)),
            ),
          ),
          
          // 导航菜单
          ListTile(
            leading: Icon(Icons.home),
            title: Text('首页'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: Icon(Icons.explore),
            title: Text('发现'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: Icon(Icons.folder),
            title: Text('本地音乐'),
            onTap: () => Navigator.pop(context),
          ),
          ListTile(
            leading: Icon(Icons.favorite),
            title: Text('我喜欢的音乐'),
            onTap: () => Navigator.pop(context),
          ),
          
          Divider(),
          
          ListTile(
            leading: Icon(Icons.settings),
            title: Text('设置'),
            onTap: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}
```

## 动画效果实现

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

### 2. 卡片悬停效果（桌面端）
```dart
MouseRegion(
  onEnter: (_) => setState(() => _isHovered = true),
  onExit: (_) => setState(() => _isHovered = false),
  child: AnimatedContainer(
    duration: Duration(milliseconds: 200),
    transform: Matrix4.identity()..scale(_isHovered ? 1.05 : 1.0),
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

### 屏幕尺寸判断
```dart
enum ScreenSize { phone, tablet, desktop }

ScreenSize getScreenSize(BuildContext context) {
  final width = MediaQuery.of(context).size.width;
  if (width < 600) return ScreenSize.phone;
  if (width < 1024) return ScreenSize.tablet;
  return ScreenSize.desktop;
}
```

### 自适应网格布局
```dart
LayoutBuilder(
  builder: (context, constraints) {
    int crossAxisCount;
    if (constraints.maxWidth < 600) {
      crossAxisCount = 2; // 手机端
    } else if (constraints.maxWidth < 1024) {
      crossAxisCount = 3; // 平板端
    } else {
      crossAxisCount = 4; // 桌面端
    }
    
    return GridView.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
      ),
      ...
    );
  },
);
```

## 与 IPC 服务集成

### 在组件中使用 IPC
```dart
class SearchPage extends StatefulWidget {
  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final ipcService = IpcService();
  List<dynamic> _searchResults = [];
  
  Future<void> _search(String query) async {
    try {
      final result = await ipcService.neteaseSearch(
        query: query,
        type: 'song',
        limit: 20,
      );
      
      setState(() {
        _searchResults = result['songs'];
      });
    } catch (e) {
      // 显示错误提示
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('搜索失败：$e')),
      );
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final song = _searchResults[index];
        return SongCard(
          song: song,
          onTap: () async {
            final url = await ipcService.neteaseGetSongUrl(song['id']);
            // 播放歌曲
          },
        );
      },
    );
  }
}
```

## 下一步计划

1. ✅ 完成基础组件（SongCard, CoverCard, PlayControlBar）
2. ✅ 完成主题配置
3. ⏳ 实现主要页面（首页、搜索、播放器）
4. ⏳ 集成 IPC 服务
5. ⏳ 添加动画和过渡效果
6. ⏳ 测试和优化性能

## 参考资源

- [SPlayer-dev UI 组件](file:///e:/Admin/Documents/MusicPlayer/SPlayer-dev/src/components/)
- [SPlayer-dev 页面布局](file:///e:/Admin/Documents/MusicPlayer/SPlayer-dev/src/views/)
- [Flutter 官方文档](https://docs.flutter.dev/)
- [Material Design 3](https://m3.material.io/)
