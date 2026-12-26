import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../blocs/blocs.dart';
import '../widgets/widgets.dart';
import '../core/ipc_service.dart';
import 'search_page.dart';
import 'settings_page.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _selectedIndex = 0;
  bool _sidebarExpanded = true;
  String _currentPageTitle = '首页';

  final List<_NavItem> _navItems = const [
    _NavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: '首页', pageTitle: '首页'),
    _NavItem(icon: Icons.explore_outlined, activeIcon: Icons.explore, label: '发现', pageTitle: '发现音乐'),
    _NavItem(icon: Icons.search_outlined, activeIcon: Icons.search, label: '搜索', pageTitle: '搜索'),
    _NavItem(icon: Icons.folder_open_outlined, activeIcon: Icons.folder, label: '本地', pageTitle: '本地音乐'),
    _NavItem(icon: Icons.favorite_outline, activeIcon: Icons.favorite, label: '喜欢', pageTitle: '我喜欢的'),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            width: _sidebarExpanded ? 220 : 72,
            child: _buildSidebar(colorScheme, isDark),
          ),
          // Main content
          Expanded(
            child: Column(
              children: [
                // Top bar
                _buildTopBar(colorScheme),
                // Page content
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _buildPage(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const PlayControlBar(),
    );
  }

  Widget _buildSidebar(ColorScheme colorScheme, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? colorScheme.surface : colorScheme.surfaceContainerLow,
        border: Border(
          right: BorderSide(
            color: colorScheme.outlineVariant.withOpacity(0.3),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // Logo
          GestureDetector(
            onTap: () => setState(() => _sidebarExpanded = !_sidebarExpanded),
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.music_note, color: colorScheme.primary, size: 24),
                  ),
                  if (_sidebarExpanded) ...[
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Archoera Music',
                          style: TextStyle(
                            color: colorScheme.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'v1.1.0',
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          // Navigation
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
              children: _navItems.asMap().entries.map((entry) {
                final index = entry.key;
                final item = entry.value;
                final selected = index == _selectedIndex;
                return _NavItemWidget(
                  item: item,
                  selected: selected,
                  expanded: _sidebarExpanded,
                  onTap: () {
                    setState(() {
                      _selectedIndex = index;
                      _currentPageTitle = item.pageTitle;
                    });
                  },
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          // Settings
          Padding(
            padding: const EdgeInsets.all(8),
            child: _NavItemWidget(
              item: const _NavItem(
                icon: Icons.settings_outlined,
                activeIcon: Icons.settings,
                label: '设置',
                pageTitle: '设置',
              ),
              selected: false,
              expanded: _sidebarExpanded,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(ColorScheme colorScheme) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? colorScheme.surface
            : colorScheme.surfaceContainerLowest,
        border: Border(
          bottom: BorderSide(
            color: colorScheme.outlineVariant.withOpacity(0.2),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          // Page title
          Text(
            _currentPageTitle,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 28,
            ),
          ),
          const SizedBox(width: 16),
          // API status
          _ApiStatusBadge(),
          const Spacer(),
          // Search button
          if (_selectedIndex != 2)
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => setState(() => _selectedIndex = 2),
              tooltip: '搜索',
            ),
        ],
      ),
    );
  }

  Widget _buildPage() {
    final key = ValueKey(_selectedIndex);
    switch (_selectedIndex) {
      case 0:
        return HomePage(key: key);
      case 1:
        return DiscoverPage(key: key);
      case 2:
        return SearchPage(key: key);
      case 3:
        return LocalMusicPage(key: key);
      case 4:
        return FavoritesPage(key: key);
      default:
        return HomePage(key: key);
    }
  }
}

class _NavItemWidget extends StatefulWidget {
  final _NavItem item;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  const _NavItemWidget({
    required this.item,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  @override
  State<_NavItemWidget> createState() => _NavItemWidgetState();
}

class _NavItemWidgetState extends State<_NavItemWidget> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: widget.expanded ? '' : widget.item.label,
      preferBelow: false,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(vertical: 2),
            padding: EdgeInsets.symmetric(
              horizontal: widget.expanded ? 16 : 12,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: widget.selected
                  ? colorScheme.primaryContainer.withOpacity(0.5)
                  : _hovered
                      ? colorScheme.surfaceContainerHighest.withOpacity(0.5)
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: widget.expanded
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                Icon(
                  widget.selected ? widget.item.activeIcon : widget.item.icon,
                  color: widget.selected ? colorScheme.primary : null,
                  size: 22,
                ),
                if (widget.expanded) ...[
                  const SizedBox(width: 12),
                  Text(
                    widget.item.label,
                    style: TextStyle(
                      color: widget.selected ? colorScheme.primary : null,
                      fontWeight: widget.selected ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ApiStatusBadge extends StatefulWidget {
  @override
  State<_ApiStatusBadge> createState() => _ApiStatusBadgeState();
}

class _ApiStatusBadgeState extends State<_ApiStatusBadge> {
  bool _isReady = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _checkStatus();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _checkStatus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _checkStatus() {
    setState(() => _isReady = IpcService.instance.isReady);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _isReady
            ? Colors.green.withOpacity(0.1)
            : colorScheme.errorContainer.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isReady ? Colors.green.withOpacity(0.3) : colorScheme.error.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: _isReady ? Colors.green : colorScheme.error,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _isReady ? 'API 已连接' : 'API 未连接',
            style: TextStyle(
              color: _isReady ? Colors.green : colorScheme.error,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final String pageTitle;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.pageTitle,
  });
}

// === Home Page ===
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colorScheme.primaryContainer,
                  colorScheme.primaryContainer.withOpacity(0.5),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _getGreeting(),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '今天想听点什么？',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.music_note, color: colorScheme.primary, size: 32),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Quick actions
          Row(
            children: [
              _QuickActionCard(
                icon: Icons.shuffle,
                label: '随机播放',
                color: colorScheme.primary,
                onTap: () => _shuffleAll(context),
              ),
              const SizedBox(width: 16),
              _QuickActionCard(
                icon: Icons.favorite,
                label: '每日推荐',
                color: Colors.pink,
                onTap: () {},
              ),
              const SizedBox(width: 16),
              _QuickActionCard(
                icon: Icons.explore,
                label: '发现新歌',
                color: Colors.orange,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Recent plays
          _SectionTitle(title: '最近播放', onMore: () {}),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: BlocBuilder<PlayerCubit, PlayerState>(
              builder: (context, state) {
                if (state.queue.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.music_off, size: 48, color: colorScheme.onSurfaceVariant),
                        const SizedBox(height: 12),
                        Text('暂无播放记录', style: TextStyle(color: colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  );
                }
                final recent = state.queue.take(6).toList();
                return ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: recent.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(right: 16),
                    child: SizedBox(
                      width: 140,
                      child: CoverCard(
                        title: recent[i].title,
                        subtitle: recent[i].artist,
                        coverUrl: recent[i].coverUrl,
                        onTap: () => context.read<PlayerCubit>().playSong(
                          recent[i],
                          queue: state.queue,
                          index: i,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 32),

          // Recommended playlists
          _SectionTitle(title: '推荐歌单', onMore: () {}),
          const SizedBox(height: 16),
          SizedBox(
            height: 200,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 6,
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.only(right: 16),
                child: SizedBox(
                  width: 160,
                  child: CoverCard(
                    title: '精选歌单 ${i + 1}',
                    subtitle: '${(i + 1) * 12} 首',
                    onTap: () {},
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 6) return '夜深了';
    if (hour < 12) return '早上好';
    if (hour < 18) return '下午好';
    return '晚上好';
  }

  void _shuffleAll(BuildContext context) {
    final state = context.read<PlayerCubit>().state;
    if (state.queue.isNotEmpty) {
      final idx = DateTime.now().millisecond % state.queue.length;
      context.read<PlayerCubit>().playSong(
        state.queue[idx],
        queue: state.queue,
        index: idx,
      );
    }
  }
}

class _QuickActionCard extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  State<_QuickActionCard> createState() => _QuickActionCardState();
}

class _QuickActionCardState extends State<_QuickActionCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Expanded(
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _hovered
                  ? widget.color.withOpacity(0.15)
                  : colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: _hovered
                  ? Border.all(color: widget.color.withOpacity(0.3), width: 2)
                  : null,
            ),
            child: Column(
              children: [
                AnimatedScale(
                  scale: _hovered ? 1.1 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: Icon(widget.icon, color: widget.color, size: 28),
                ),
                const SizedBox(height: 12),
                Text(
                  widget.label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback onMore;

  const _SectionTitle({required this.title, required this.onMore});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        TextButton.icon(
          onPressed: onMore,
          icon: const Icon(Icons.arrow_forward, size: 18),
          label: const Text('更多'),
        ),
      ],
    );
  }
}

// === Discover Page ===
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        // Tabs
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: TabBar(
            controller: _tabController,
            indicatorSize: TabBarIndicatorSize.label,
            indicator: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            indicatorPadding: const EdgeInsets.symmetric(horizontal: -8, vertical: 4),
            labelColor: colorScheme.primary,
            unselectedLabelColor: colorScheme.onSurfaceVariant,
            tabs: const [
              Tab(text: '歌单广场'),
              Tab(text: '排行榜'),
              Tab(text: '热门歌手'),
              Tab(text: '最新音乐'),
            ],
          ),
        ),
        // Content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _DiscoverContent(type: 'playlists'),
              _DiscoverContent(type: 'toplists'),
              _DiscoverContent(type: 'artists'),
              _DiscoverContent(type: 'new'),
            ],
          ),
        ),
      ],
    );
  }
}

class _DiscoverContent extends StatelessWidget {
  final String type;
  const _DiscoverContent({required this.type});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Placeholder content
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getIcon(),
            size: 64,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Text(
            _getTitle(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '功能即将上线',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIcon() {
    switch (type) {
      case 'playlists':
        return Icons.queue_music;
      case 'toplists':
        return Icons.trending_up;
      case 'artists':
        return Icons.people;
      case 'new':
        return Icons.new_releases;
      default:
        return Icons.explore;
    }
  }

  String _getTitle() {
    switch (type) {
      case 'playlists':
        return '歌单广场';
      case 'toplists':
        return '排行榜';
      case 'artists':
        return '热门歌手';
      case 'new':
        return '最新音乐';
      default:
        return '发现';
    }
  }
}

// === Local Music Page ===
class LocalMusicPage extends StatelessWidget {
  const LocalMusicPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.folder_open, size: 64, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            '本地音乐',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '扫描本地音乐文件功能即将上线',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.create_new_folder),
            label: const Text('添加音乐文件夹'),
          ),
        ],
      ),
    );
  }
}

// === Favorites Page ===
class FavoritesPage extends StatelessWidget {
  const FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.favorite_border, size: 64, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            '我喜欢的音乐',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '播放歌曲后点击喜欢即可收藏',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}