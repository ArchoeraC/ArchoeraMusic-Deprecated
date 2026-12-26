import 'package:flutter/material.dart';
import '../models/models.dart';

class LyricView extends StatefulWidget {
  final Lyric lyric;
  final Duration position;
  final VoidCallback? onTapLine;

  const LyricView({
    super.key,
    required this.lyric,
    required this.position,
    this.onTapLine,
  });

  @override
  State<LyricView> createState() => _LyricViewState();
}

class _LyricViewState extends State<LyricView> {
  final ScrollController _scrollController = ScrollController();
  int _lastIndex = -1;

  @override
  void didUpdateWidget(LyricView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scrollToCurrent();
  }

  void _scrollToCurrent() {
    if (widget.lyric.lines.isEmpty) return;
    final currentIndex = widget.lyric.getCurrentIndex(widget.position);
    if (currentIndex == _lastIndex || currentIndex < 0) return;
    _lastIndex = currentIndex;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final targetOffset = (currentIndex * 50.0) - (_scrollController.position.viewportDimension / 3);
      _scrollController.animateTo(
        targetOffset.clamp(0.0, _scrollController.position.maxScrollExtent),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (widget.lyric.lines.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lyrics_outlined, size: 48, color: colorScheme.onSurfaceVariant.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              '暂无歌词',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    final currentIndex = widget.lyric.getCurrentIndex(widget.position);

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 200),
      itemCount: widget.lyric.lines.length,
      itemBuilder: (context, index) {
        final line = widget.lyric.lines[index];
        final isCurrent = index == currentIndex;
        final distance = (index - currentIndex).abs();

        return GestureDetector(
          onTap: widget.onTapLine,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: isCurrent
                  ? 1.0
                  : distance <= 2
                      ? 0.7
                      : distance <= 5
                          ? 0.4
                          : 0.2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    style: theme.textTheme.bodyLarge!.copyWith(
                      color: isCurrent
                          ? colorScheme.primary
                          : colorScheme.onSurface,
                      fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                      fontSize: isCurrent ? 18 : 15,
                    ),
                    child: Text(line.text),
                  ),
                  if (line.translation != null) ...[
                    const SizedBox(height: 2),
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      style: theme.textTheme.bodySmall!.copyWith(
                        color: isCurrent
                            ? colorScheme.primary.withOpacity(0.8)
                            : colorScheme.onSurfaceVariant.withOpacity(0.6),
                        fontSize: isCurrent ? 14 : 12,
                      ),
                      child: Text(line.translation!),
                    ),
                  ],
                  if (line.romaji != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      line.romaji!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant.withOpacity(0.4),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
