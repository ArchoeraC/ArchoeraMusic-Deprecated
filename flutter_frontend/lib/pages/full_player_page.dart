import 'dart:ui' show ImageFilter;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../blocs/player_cubit.dart';
import '../widgets/lyric_view.dart';
import '../widgets/empty_state.dart';

class FullPlayerPage extends StatefulWidget {
  const FullPlayerPage({super.key});

  @override
  State<FullPlayerPage> createState() => _FullPlayerPageState();
}

class _FullPlayerPageState extends State<FullPlayerPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _coverRotationController;

  @override
  void initState() {
    super.initState();
    _coverRotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    );
  }

  @override
  void dispose() {
    _coverRotationController.dispose();
    super.dispose();
  }

  void _updateRotation(PlayerState state) {
    if (state.isPlaying) {
      if (!_coverRotationController.isAnimating) {
        _coverRotationController.repeat();
      }
    } else {
      _coverRotationController.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.keyboard_arrow_down, size: 32),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('正在播放'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.more_vert),
            onPressed: () {},
          ),
        ],
      ),
      body: BlocBuilder<PlayerCubit, PlayerState>(
        builder: (context, state) {
          _updateRotation(state);

          if (!state.hasSong) {
            return const EmptyState(
              icon: Icons.music_note,
              title: '暂无播放',
              subtitle: '选择一首歌曲开始播放',
            );
          }

          final isWide = MediaQuery.of(context).size.width > 800;

          return Stack(
            children: [
              // Blurred background
              if (state.currentSong!.coverUrl != null)
                Positioned.fill(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedNetworkImage(
                        imageUrl: state.currentSong!.coverUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const SizedBox.shrink(),
                      ),
                      // Dark overlay for readability
                      Container(
                        color: Theme.of(context)
                            .colorScheme
                            .surface
                            .withOpacity(0.85),
                      ),
                      BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
                        child: const SizedBox.expand(),
                      ),
                    ],
                  ),
                ),

              // Content
              if (isWide)
                _buildWideLayout(context, state)
              else
                _buildNarrowLayout(context, state),
            ],
          );
        },
      ),
    );
  }

  Widget _buildWideLayout(BuildContext context, PlayerState state) {
    return Row(
      children: [
        // Left: Cover + Controls
        Expanded(
          flex: 5,
          child: _CoverSection(
            state: state,
            rotationController: _coverRotationController,
          ),
        ),
        // Right: Lyrics
        Expanded(
          flex: 5,
          child: LyricView(
            lyric: state.lyric,
            position: state.position,
          ),
        ),
      ],
    );
  }

  Widget _buildNarrowLayout(BuildContext context, PlayerState state) {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 20),
          _CoverSection(
            state: state,
            compact: true,
            rotationController: _coverRotationController,
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 300,
            child: LyricView(
              lyric: state.lyric,
              position: state.position,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverSection extends StatelessWidget {
  final PlayerState state;
  final bool compact;
  final AnimationController rotationController;

  const _CoverSection({
    required this.state,
    required this.rotationController,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final size = compact ? 220.0 : 280.0;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: compact ? MainAxisAlignment.start : MainAxisAlignment.center,
        children: [
          // Cover art with rotation animation
          SizedBox(
            width: size,
            height: size,
            child: AnimatedBuilder(
              animation: rotationController,
              builder: (context, child) {
                return Transform.rotate(
                  angle: rotationController.value * 2 * math.pi,
                  child: child,
                );
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size / 2),
                  color: colorScheme.surfaceContainerHighest,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.4),
                      blurRadius: 30,
                      offset: const Offset(0, 12),
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: colorScheme.primary.withOpacity(0.15),
                      blurRadius: 50,
                      spreadRadius: 10,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(size / 2),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Cover image
                      state.currentSong!.coverUrl != null
                          ? CachedNetworkImage(
                              imageUrl: state.currentSong!.coverUrl!,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) =>
                                  const _VinylPlaceholder(),
                            )
                          : const _VinylPlaceholder(),
                      // Vinyl record overlay - center hole + grooves
                      if (state.currentSong!.coverUrl != null)
                        CustomPaint(
                          painter: _VinylOverlayPainter(
                            holeRadius: size * 0.08,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),

          // Song info
          Text(
            state.currentSong!.title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            state.currentSong!.artist,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (state.currentSong!.album != null) ...[
            const SizedBox(height: 2),
            Text(
              state.currentSong!.album!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant.withOpacity(0.7),
              ),
            ),
          ],
          const SizedBox(height: 24),

          // Progress
          _ProgressSlider(state: state),
          const SizedBox(height: 16),

          // Controls
          _MainControls(state: state),
        ],
      ),
    );
  }
}

/// Vinyl record center hole and grooves overlay
class _VinylOverlayPainter extends CustomPainter {
  final double holeRadius;

  _VinylOverlayPainter({required this.holeRadius});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Grooves (concentric rings)
    final groovePaint = Paint()
      ..color = Colors.black.withOpacity(0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;

    for (double r = holeRadius * 2; r < size.width / 2; r += 4) {
      canvas.drawCircle(center, r, groovePaint);
    }

    // Center hole
    final holePaint = Paint()
      ..color = const Color(0xFF1A1A2E)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, holeRadius, holePaint);

    // Center dot
    final dotPaint = Paint()
      ..color = const Color(0xFF333355)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, holeRadius * 0.4, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Placeholder when no cover image
class _VinylPlaceholder extends StatelessWidget {
  const _VinylPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            const Color(0xFF2A2A3E),
            const Color(0xFF1A1A2E),
            const Color(0xFF0F0F1A),
          ],
          stops: const [0.0, 0.3, 1.0],
        ),
      ),
      child: const Center(
        child: Icon(Icons.music_note, size: 80, color: Color(0xFF4A4A6A)),
      ),
    );
  }
}

class _ProgressSlider extends StatelessWidget {
  final PlayerState state;
  const _ProgressSlider({required this.state});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final cubit = context.read<PlayerCubit>();

    final duration = state.duration.inMilliseconds.toDouble();
    final position = state.position.inMilliseconds.toDouble();
    final value = duration > 0 ? (position / duration).clamp(0.0, 1.0) : 0.0;

    return Column(
      children: [
        SliderTheme(
          data: SliderThemeData(
            activeTrackColor: colorScheme.primary,
            inactiveTrackColor: colorScheme.surfaceContainerHighest,
            thumbColor: colorScheme.primary,
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: value,
            onChanged: (v) {
              if (duration > 0) {
                cubit.seekTo(Duration(milliseconds: (v * duration).round()));
              }
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_formatDuration(state.position),
                  style: Theme.of(context).textTheme.bodySmall),
              Text(_formatDuration(state.duration),
                  style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}

class _MainControls extends StatelessWidget {
  final PlayerState state;
  const _MainControls({required this.state});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PlayerCubit>();
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Playback mode
        IconButton(
          icon: Icon(
            state.playbackMode == PlaybackMode.shuffle
                ? Icons.shuffle
                : state.playbackMode == PlaybackMode.loopOne
                    ? Icons.repeat_one
                    : Icons.repeat,
            size: 22,
          ),
          color: state.playbackMode != PlaybackMode.sequential
              ? colorScheme.primary
              : null,
          onPressed: () => cubit.togglePlaybackMode(),
        ),
        const SizedBox(width: 12),
        // Previous
        IconButton(
          icon: const Icon(Icons.skip_previous, size: 32),
          onPressed: () => cubit.playPrevious(),
        ),
        const SizedBox(width: 12),
        // Play/Pause with animated transition
        Container(
          decoration: BoxDecoration(
            color: colorScheme.primary,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withOpacity(0.3),
                blurRadius: 16,
                spreadRadius: 2,
              ),
            ],
          ),
          child: IconButton(
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, animation) {
                return ScaleTransition(
                  scale: Tween<double>(begin: 0.5, end: 1.0).animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
                  ),
                  child: child,
                );
              },
              child: Icon(
                state.isPlaying ? Icons.pause : Icons.play_arrow,
                key: ValueKey(state.isPlaying),
                color: colorScheme.onPrimary,
                size: 36,
              ),
            ),
            onPressed: () => cubit.togglePlay(),
          ),
        ),
        const SizedBox(width: 12),
        // Next
        IconButton(
          icon: const Icon(Icons.skip_next, size: 32),
          onPressed: () => cubit.playNext(),
        ),
        const SizedBox(width: 12),
        // Speed
        IconButton(
          icon: Text(
            '${state.speed}x',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: state.speed != 1.0 ? colorScheme.primary : null,
            ),
          ),
          onPressed: () {
            final speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
            final idx = speeds.indexOf(state.speed);
            final next = speeds[(idx + 1) % speeds.length];
            cubit.setSpeed(next);
          },
        ),
      ],
    );
  }
}


