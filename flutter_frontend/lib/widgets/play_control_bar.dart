import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../blocs/player_cubit.dart';
import '../pages/full_player_page.dart';
import 'song_tile.dart';

class PlayControlBar extends StatefulWidget {
  const PlayControlBar({super.key});

  @override
  State<PlayControlBar> createState() => _PlayControlBarState();
}

class _PlayControlBarState extends State<PlayControlBar> {
  bool _progressHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return BlocBuilder<PlayerCubit, PlayerState>(
      builder: (context, state) {
        return Container(
          height: 72,
          decoration: BoxDecoration(
            color: colorScheme.surface.withOpacity(0.85),
            border: Border(
              top: BorderSide(
                color: colorScheme.outlineVariant.withOpacity(0.3),
              ),
            ),
          ),
          child: ClipRect(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Column(
                children: [
                  // Progress bar
                  if (state.hasSong)
                    _ProgressBar(
                      state: state,
                      hovered: _progressHovered,
                      onHoverChanged: (v) => setState(() => _progressHovered = v),
                    ),
                  // Controls
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          // Song info with cover
                          Expanded(child: _SongInfo(state: state)),
                          // Playback controls
                          _PlaybackControls(state: state),
                          // Right controls
                          Expanded(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                _PlaybackModeButton(state: state),
                                IconButton(
                                  icon: Icon(
                                    state.volume > 0.5
                                        ? Icons.volume_up
                                        : state.volume > 0
                                            ? Icons.volume_down
                                            : Icons.volume_off,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    context.read<PlayerCubit>().setVolume(
                                        state.volume > 0 ? 0 : 1.0);
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.queue_music, size: 22),
                                  onPressed: () => _showQueue(context),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => const _QueueSheet(),
    );
  }
}

class _ProgressBar extends StatefulWidget {
  final PlayerState state;
  final bool hovered;
  final ValueChanged<bool> onHoverChanged;

  const _ProgressBar({
    required this.state,
    required this.hovered,
    required this.onHoverChanged,
  });

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar> {
  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlayerCubit>();
    final colorScheme = Theme.of(context).colorScheme;

    final duration = widget.state.duration.inMilliseconds.toDouble();
    final position = widget.state.position.inMilliseconds.toDouble();
    final trackHeight = widget.hovered ? 4.0 : 2.0;

    return MouseRegion(
      onEnter: (_) => widget.onHoverChanged(true),
      onExit: (_) => widget.onHoverChanged(false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: widget.hovered ? 8 : 3,
        curve: Curves.easeOut,
        child: SliderTheme(
          data: SliderThemeData(
            activeTrackColor: colorScheme.primary,
            inactiveTrackColor: colorScheme.surfaceContainerHighest,
            thumbColor: colorScheme.primary,
            trackHeight: trackHeight,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: widget.hovered ? 6 : 0,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
          ),
          child: Slider(
            value: duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0,
            onChanged: (v) {
              if (duration > 0) {
                cubit.seekTo(Duration(milliseconds: (v * duration).round()));
              }
            },
          ),
        ),
      ),
    );
  }
}

class _SongInfo extends StatelessWidget {
  final PlayerState state;
  const _SongInfo({required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!state.hasSong) {
      return const SizedBox.shrink();
    }

    return GestureDetector(
      onTap: () {
        // Navigate to full player
        Navigator.of(context).push(
          PageRouteBuilder(
            pageBuilder: (_, __, ___) => const FullPlayerPage(),
            transitionsBuilder: (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                )),
                child: child,
              );
            },
          ),
        );
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Cover thumbnail with rounded corners
          Hero(
            tag: 'cover_${state.currentSong!.id}',
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: colorScheme.surfaceContainerHighest,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: state.currentSong!.coverUrl != null &&
                        state.currentSong!.coverUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: state.currentSong!.coverUrl!,
                        fit: BoxFit.cover,
                        placeholder: (_, __) =>
                            const Icon(Icons.music_note, size: 20),
                        errorWidget: (_, __, ___) =>
                            const Icon(Icons.music_note, size: 20),
                      )
                    : const Icon(Icons.music_note, size: 22),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.currentSong!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  state.currentSong!.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlaybackControls extends StatefulWidget {
  final PlayerState state;
  const _PlaybackControls({required this.state});

  @override
  State<_PlaybackControls> createState() => _PlaybackControlsState();
}

class _PlaybackControlsState extends State<_PlaybackControls>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (widget.state.isPlaying) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _PlaybackControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.isPlaying && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!widget.state.isPlaying && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlayerCubit>();
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.skip_previous, size: 28),
          onPressed: widget.state.hasQueue ? () => cubit.playPrevious() : null,
        ),
        const SizedBox(width: 4),
        // Animated play/pause button with pulse glow
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: colorScheme.primary,
            shape: BoxShape.circle,
            boxShadow: widget.state.isPlaying
                ? [
                    BoxShadow(
                      color: colorScheme.primary.withOpacity(0.4),
                      blurRadius: 8 + 4 * _pulseController.value,
                      spreadRadius: 1,
                    ),
                  ]
                : [],
          ),
          child: IconButton(
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (child, animation) {
                return ScaleTransition(
                  scale: animation,
                  child: child,
                );
              },
              child: Icon(
                widget.state.isLoading
                    ? Icons.hourglass_empty
                    : widget.state.isPlaying
                        ? Icons.pause
                        : Icons.play_arrow,
                key: ValueKey(widget.state.isPlaying),
                color: colorScheme.onPrimary,
                size: 28,
              ),
            ),
            onPressed: widget.state.hasSong
                ? () => cubit.togglePlay()
                : null,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          icon: const Icon(Icons.skip_next, size: 28),
          onPressed: widget.state.hasQueue ? () => cubit.playNext() : null,
        ),
      ],
    );
  }
}

class _PlaybackModeButton extends StatelessWidget {
  final PlayerState state;
  const _PlaybackModeButton({required this.state});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    String tooltip;
    switch (state.playbackMode) {
      case PlaybackMode.sequential:
        icon = Icons.repeat;
        tooltip = '顺序播放';
      case PlaybackMode.loopAll:
        icon = Icons.repeat;
        tooltip = '列表循环';
      case PlaybackMode.loopOne:
        icon = Icons.repeat_one;
        tooltip = '单曲循环';
      case PlaybackMode.shuffle:
        icon = Icons.shuffle;
        tooltip = '随机播放';
    }

    return IconButton(
      icon: Icon(icon, size: 20),
      tooltip: tooltip,
      color: state.playbackMode != PlaybackMode.sequential
          ? Theme.of(context).colorScheme.primary
          : null,
      onPressed: () => context.read<PlayerCubit>().togglePlaybackMode(),
    );
  }
}

class _QueueSheet extends StatelessWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<PlayerCubit, PlayerState>(
      builder: (context, state) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          maxChildSize: 0.8,
          minChildSize: 0.2,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                // Drag handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.onSurfaceVariant.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('播放队列 (${state.queue.length})',
                          style: theme.textTheme.titleMedium),
                      TextButton(
                        onPressed: () {
                          context.read<PlayerCubit>().clearQueue();
                          Navigator.pop(context);
                        },
                        child: const Text('清空'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: state.queue.isEmpty
                      ? const Center(child: Text('队列为空'))
                      : ListView.builder(
                          controller: scrollController,
                          itemCount: state.queue.length,
                          itemBuilder: (_, i) {
                            final song = state.queue[i];
                            return SongTile(
                              song: song,
                              index: i,
                              isCurrent: i == state.queueIndex,
                              isPlaying: i == state.queueIndex && state.isPlaying,
                              onTap: () {
                                context.read<PlayerCubit>().playSong(
                                      song,
                                      queue: state.queue,
                                      index: i,
                                    );
                              },
                              onMoreTap: () {
                                context.read<PlayerCubit>().removeFromQueue(i);
                              },
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}


