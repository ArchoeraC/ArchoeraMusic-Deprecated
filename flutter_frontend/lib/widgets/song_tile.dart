import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/models.dart';

class SongTile extends StatefulWidget {
  final Song song;
  final int? index;
  final bool isPlaying;
  final bool isCurrent;
  final VoidCallback? onTap;
  final VoidCallback? onPlayTap;
  final VoidCallback? onMoreTap;

  const SongTile({
    super.key,
    required this.song,
    this.index,
    this.isPlaying = false,
    this.isCurrent = false,
    this.onTap,
    this.onPlayTap,
    this.onMoreTap,
  });

  @override
  State<SongTile> createState() => _SongTileState();
}

class _SongTileState extends State<SongTile>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  late AnimationController _animController;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.isPlaying) _animController.repeat();
  }

  @override
  void didUpdateWidget(SongTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_animController.isAnimating) {
      _animController.repeat();
    } else if (!widget.isPlaying && _animController.isAnimating) {
      _animController.stop();
      _animController.value = 0;
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        selected: widget.isCurrent,
        selectedTileColor: colorScheme.primaryContainer.withOpacity(0.15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        leading: _buildLeading(colorScheme),
        title: Text(
          widget.song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: widget.isCurrent ? colorScheme.primary : null,
            fontWeight: widget.isCurrent ? FontWeight.w600 : null,
          ),
        ),
        subtitle: Row(
          children: [
            Text(
              widget.song.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (widget.song.album != null) ...[
              const SizedBox(width: 4),
              Text('·', style: TextStyle(color: colorScheme.onSurfaceVariant)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  widget.song.album!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                widget.song.providerName,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onTertiaryContainer,
                  fontSize: 10,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 40,
              child: _hovered
                  ? IconButton(
                      icon: const Icon(Icons.play_arrow, size: 20),
                      onPressed: widget.onPlayTap ?? widget.onTap,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    )
                  : Text(
                      widget.song.displayDuration,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                    ),
            ),
            if (widget.onMoreTap != null)
              IconButton(
                icon: const Icon(Icons.more_vert, size: 18),
                onPressed: widget.onMoreTap,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
          ],
        ),
        onTap: widget.onTap,
      ),
    );
  }

  Widget _buildLeading(ColorScheme colorScheme) {
    if (widget.index != null) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: _hovered
              ? IconButton(
                  icon: const Icon(Icons.play_arrow, size: 20),
                  onPressed: widget.onPlayTap ?? widget.onTap,
                  padding: EdgeInsets.zero,
                  color: widget.isCurrent ? colorScheme.primary : null,
                )
              : widget.isCurrent && widget.isPlaying
                  ? AudioBarsIndicator(
                      color: colorScheme.primary,
                      animation: _animController,
                    )
                  : Text(
                      '${widget.index! + 1}',
                      style: TextStyle(
                        color: widget.isCurrent ? colorScheme.primary : null,
                      ),
                    ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: widget.song.coverUrl != null && widget.song.coverUrl!.isNotEmpty
          ? CachedNetworkImage(
              imageUrl: widget.song.coverUrl!,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(
                width: 40,
                height: 40,
                color: colorScheme.surfaceContainerHighest,
                child: const Icon(Icons.music_note, size: 20),
              ),
              errorWidget: (_, __, ___) => Container(
                width: 40,
                height: 40,
                color: colorScheme.surfaceContainerHighest,
                child: const Icon(Icons.music_note, size: 20),
              ),
            )
          : Container(
              width: 40,
              height: 40,
              color: colorScheme.surfaceContainerHighest,
              child: const Icon(Icons.music_note, size: 20),
            ),
    );
  }
}

/// Animated equalizer bars indicator for currently playing song
class AudioBarsIndicator extends AnimatedWidget {
  final Color color;

  const AudioBarsIndicator({
    super.key,
    required this.color,
    required Animation<double> animation,
  }) : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final t = animation.value;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(4, (i) {
        final phase = (t * 2 * math.pi + i * 1.2) % (2 * math.pi);
        final normalized = (0.5 + 0.5 * math.sin(phase)).clamp(0.15, 1.0);
        final height = 6.0 + 14.0 * normalized;
        return Container(
          width: 3,
          height: height,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1.5),
          ),
        );
      }),
    );
  }
}
