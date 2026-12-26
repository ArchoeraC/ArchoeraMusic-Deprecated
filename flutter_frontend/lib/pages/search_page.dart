import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../blocs/blocs.dart';
import '../models/models.dart';
import '../widgets/widgets.dart';
import '../core/ipc_service.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> with SingleTickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  late TabController _tabController;
  bool _isSearching = false;
  String _currentQuery = '';

  final List<String> _hotKeywords = [
    '周杰伦', '陈奕迅', '林俊杰', '邓紫棋',
    '薛之谦', '毛不易', '李荣浩', '张杰',
    'Taylor Swift', 'Ed Sheeran', 'Adele', 'Beyonce',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        final types = SearchType.values;
        if (_tabController.index < types.length) {
          context.read<SearchCubit>().setType(types[_tabController.index]);
        }
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _doSearch(String query) {
    if (query.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSearching = true;
      _currentQuery = query.trim();
    });
    context.read<SearchCubit>().search(query.trim());
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Column(
      children: [
        // Search header
        Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search bar
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(Icons.search, color: colorScheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        decoration: InputDecoration(
                          hintText: '搜索歌曲、歌手、专辑...',
                          border: InputBorder.none,
                          hintStyle: TextStyle(color: colorScheme.onSurfaceVariant),
                        ),
                        textInputAction: TextInputAction.search,
                        onSubmitted: _doSearch,
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    if (_controller.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear, size: 20),
                        onPressed: () {
                          _controller.clear();
                          setState(() {
                            _isSearching = false;
                            _currentQuery = '';
                          });
                          context.read<SearchCubit>().clear();
                        },
                      ),
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      child: ElevatedButton(
                        onPressed: () => _doSearch(_controller.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: colorScheme.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                        ),
                        child: const Text('搜索'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // Results area
        Expanded(
          child: BlocBuilder<SearchCubit, SearchState>(
            builder: (context, state) {
              // Show hot keywords when not searching
              if (!_isSearching || _currentQuery.isEmpty) {
                return _buildHotKeywords(colorScheme, theme);
              }

              // Show loading
              if (state.isLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              // Show error
              if (state.error != null) {
                return _buildError(state.error!, state.query);
              }

              // Show no results
              if (state.result.isEmpty) {
                return _buildNoResults(state.query);
              }

              // Show results with tabs
              return _buildResults(state, colorScheme);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildHotKeywords(ColorScheme colorScheme, ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // API status warning
          if (!IpcService.instance.isReady)
            Container(
              margin: const EdgeInsets.only(bottom: 24),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer.withOpacity(0.3),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.error.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber, color: colorScheme.error),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'API 服务未连接，搜索功能暂时不可用',
                      style: TextStyle(color: colorScheme.error),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      try {
                        await IpcService.instance.start();
                        setState(() {});
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('启动 API 失败: $e')),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.error,
                      foregroundColor: colorScheme.onError,
                    ),
                    child: const Text('重试'),
                  ),
                ],
              ),
            ),

          // Hot keywords title
          Row(
            children: [
              Icon(Icons.local_fire_department, color: Colors.orange),
              const SizedBox(width: 8),
              Text(
                '热门搜索',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Keywords grid
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _hotKeywords.map((kw) {
              return ActionChip(
                label: Text(kw),
                onPressed: () {
                  _controller.text = kw;
                  _doSearch(kw);
                },
                side: BorderSide(color: colorScheme.outlineVariant),
                backgroundColor: colorScheme.surfaceContainerHighest,
                labelStyle: TextStyle(color: colorScheme.onSurface),
              );
            }).toList(),
          ),
          const SizedBox(height: 32),

          // Recent searches (placeholder)
          Row(
            children: [
              Icon(Icons.history, color: colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(
                '搜索历史',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '暂无搜索历史',
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError(String error, String query) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 64, color: colorScheme.error),
          const SizedBox(height: 16),
          Text(
            '搜索出错',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            error,
            style: TextStyle(color: colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => _doSearch(query),
            icon: const Icon(Icons.refresh),
            label: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResults(String query) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search_off, size: 64, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            '未找到 "$query" 的相关结果',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '试试其他关键词',
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _buildResults(SearchState state, ColorScheme colorScheme) {
    return Column(
      children: [
        // Results header with tabs
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Text(
                '"${state.query}" 的搜索结果',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '共 ${state.filteredSongs.length + state.result.albums.length + state.result.artists.length + state.result.playlists.length} 个结果',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),

        // Tabs
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
            tabs: [
              Tab(text: '歌曲 (${state.filteredSongs.length})'),
              Tab(text: '专辑 (${state.result.albums.length})'),
              Tab(text: '歌手 (${state.result.artists.length})'),
              Tab(text: '歌单 (${state.result.playlists.length})'),
            ],
          ),
        ),

        // Results content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildSongResults(state, colorScheme),
              _buildAlbumResults(state),
              _buildArtistResults(state),
              _buildPlaylistResults(state),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSongResults(SearchState state, ColorScheme colorScheme) {
    final songs = state.filteredSongs;
    if (songs.isEmpty) {
      return const Center(child: Text('暂无歌曲结果'));
    }

    return Column(
      children: [
        // Provider filter
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(
            children: [
              Text('来源:', style: TextStyle(color: colorScheme.onSurfaceVariant)),
              const SizedBox(width: 12),
              _FilterChip(
                label: '全部',
                selected: state.filterProvider == null,
                onSelected: () => context.read<SearchCubit>().filterByProvider(null),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: '网易云',
                selected: state.filterProvider == MusicProvider.netease,
                onSelected: () => context.read<SearchCubit>().filterByProvider(MusicProvider.netease),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: '酷狗',
                selected: state.filterProvider == MusicProvider.kugou,
                onSelected: () => context.read<SearchCubit>().filterByProvider(MusicProvider.kugou),
              ),
              const SizedBox(width: 8),
              _FilterChip(
                label: '酷我',
                selected: state.filterProvider == MusicProvider.kuwo,
                onSelected: () => context.read<SearchCubit>().filterByProvider(MusicProvider.kuwo),
              ),
            ],
          ),
        ),

        // Song list
        Expanded(
          child: ListView.builder(
            itemCount: songs.length,
            itemBuilder: (_, i) {
              final song = songs[i];
              return SongTile(
                song: song,
                index: i,
                isCurrent: false,
                isPlaying: false,
                onTap: () => _playSong(song, songs, i),
                onPlayTap: () => _playSong(song, songs, i),
              );
            },
          ),
        ),
      ],
    );
  }

  void _playSong(Song song, List<Song> songs, int index) {
    context.read<PlayerCubit>().playSong(song, queue: songs, index: index);
  }

  Widget _buildAlbumResults(SearchState state) {
    if (state.result.albums.isEmpty) {
      return const Center(child: Text('暂无专辑结果'));
    }

    return GridView.builder(
      padding: const EdgeInsets.all(24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.75,
      ),
      itemCount: state.result.albums.length,
      itemBuilder: (_, i) {
        final album = state.result.albums[i];
        return CoverCard(
          title: album.name,
          subtitle: album.artist,
          coverUrl: album.coverUrl,
          onTap: () {},
        );
      },
    );
  }

  Widget _buildArtistResults(SearchState state) {
    if (state.result.artists.isEmpty) {
      return const Center(child: Text('暂无歌手结果'));
    }

    return GridView.builder(
      padding: const EdgeInsets.all(24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 160,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.8,
      ),
      itemCount: state.result.artists.length,
      itemBuilder: (_, i) {
        final artist = state.result.artists[i];
        return CoverCard(
          title: artist.name,
          subtitle: '${artist.songCount ?? 0} 首歌曲',
          coverUrl: artist.coverUrl,
          onTap: () {},
        );
      },
    );
  }

  Widget _buildPlaylistResults(SearchState state) {
    if (state.result.playlists.isEmpty) {
      return const Center(child: Text('暂无歌单结果'));
    }

    return GridView.builder(
      padding: const EdgeInsets.all(24),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.75,
      ),
      itemCount: state.result.playlists.length,
      itemBuilder: (_, i) {
        final pl = state.result.playlists[i];
        return CoverCard(
          title: pl.name,
          subtitle: '${pl.trackCount ?? 0} 首',
          coverUrl: pl.coverUrl,
          onTap: () {},
        );
      },
    );
  }
}

class _FilterChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  State<_FilterChip> createState() => _FilterChipState();
}

class _FilterChipState extends State<_FilterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onSelected,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: widget.selected
                ? colorScheme.primaryContainer
                : _hovered
                    ? colorScheme.surfaceContainerHighest
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: widget.selected
                  ? colorScheme.primary
                  : colorScheme.outlineVariant,
              width: widget.selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              color: widget.selected ? colorScheme.primary : colorScheme.onSurface,
              fontWeight: widget.selected ? FontWeight.w600 : null,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}