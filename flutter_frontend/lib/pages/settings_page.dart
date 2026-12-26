import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../blocs/settings_cubit.dart';
import 'login_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () => context.read<SettingsCubit>().clearCache(),
                tooltip: 'Reset settings',
              ),
            ],
          ),
          body: ListView(
            children: [
              // User section
              _UserSection(state: state),
              const Divider(height: 32),

              // Player section
              _SectionHeader(title: 'Player'),
              SwitchListTile(
                title: const Text('Auto play'),
                subtitle: const Text('Start playing when app opens'),
                value: state.autoPlay,
                onChanged: (v) => context.read<SettingsCubit>().setAutoPlay(v),
              ),
              SwitchListTile(
                title: const Text('Remember last track'),
                subtitle: const Text('Continue from where you left off'),
                value: state.rememberLastTrack,
                onChanged: (v) => context.read<SettingsCubit>().setRememberLastTrack(v),
              ),
              SwitchListTile(
                title: const Text('Crossfade'),
                subtitle: const Text('Smooth transition between tracks'),
                value: state.fadeEnabled,
                onChanged: (v) => context.read<SettingsCubit>().setFadeEnabled(v),
              ),
              if (state.fadeEnabled)
                ListTile(
                  title: const Text('Crossfade duration'),
                  subtitle: Text('${state.fadeDuration} ms'),
                  trailing: Slider(
                    value: state.fadeDuration.toDouble(),
                    min: 100,
                    max: 3000,
                    divisions: 29,
                    onChanged: (v) => context.read<SettingsCubit>().setFadeDuration(v.round()),
                  ),
                ),
              SwitchListTile(
                title: const Text('Loudness normalization'),
                subtitle: const Text('Balance volume across different songs'),
                value: state.loudnessNormalization,
                onChanged: (v) => context.read<SettingsCubit>().setLoudnessNormalization(v),
              ),

              const Divider(height: 32),
              _SectionHeader(title: 'Audio Backend'),
              ListTile(
                title: const Text('Audio decoder'),
                subtitle: Text(_getBackendName(state.audioBackend)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showBackendSelector(context, state),
              ),
              _BackendInfoCard(backend: state.audioBackend),

              const Divider(height: 32),
              _SectionHeader(title: 'Media'),
              SwitchListTile(
                title: const Text('System media controls'),
                subtitle: const Text('Show controls in taskbar/notification'),
                value: state.systemMediaControls,
                onChanged: (v) => context.read<SettingsCubit>().setSystemMediaControls(v),
              ),

              const Divider(height: 32),
              _SectionHeader(title: 'Library'),
              ListTile(
                title: const Text('Music folders'),
                subtitle: Text(
                  state.scanDirs.isEmpty 
                    ? 'No folders configured' 
                    : '${state.scanDirs.length} folders',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showFolderSelector(context, state),
              ),

              const Divider(height: 32),
              _SectionHeader(title: 'Appearance'),
              ListTile(
                title: const Text('Theme'),
                subtitle: Text(_getThemeName(state.themeMode)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showThemeSelector(context, state),
              ),
              ListTile(
                title: const Text('Accent color'),
                subtitle: Text(state.accentColor),
                trailing: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: _getAccentColor(state.accentColor),
                    shape: BoxShape.circle,
                  ),
                ),
                onTap: () => _showAccentColorSelector(context, state),
              ),

              const Divider(height: 32),
              _SectionHeader(title: 'Lyrics'),
              SwitchListTile(
                title: const Text('Show translation'),
                subtitle: const Text('Display translated lyrics when available'),
                value: state.showTranslation,
                onChanged: (v) => context.read<SettingsCubit>().setShowTranslation(v),
              ),
              SwitchListTile(
                title: const Text('Show romanization'),
                subtitle: const Text('Display romanized lyrics (e.g., Pinyin)'),
                value: state.showRomanization,
                onChanged: (v) => context.read<SettingsCubit>().setShowRomanization(v),
              ),

              const Divider(height: 32),
              _SectionHeader(title: 'Cache'),
              ListTile(
                title: const Text('Cache directory'),
                subtitle: Text(state.cacheDir.isEmpty ? 'Default' : state.cacheDir),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _selectCacheDir(context),
              ),
              ListTile(
                title: const Text('Cache size limit'),
                subtitle: Text('${state.cacheSizeLimit} GB'),
                trailing: Slider(
                  value: state.cacheSizeLimit.toDouble(),
                  min: 1,
                  max: 50,
                  divisions: 49,
                  onChanged: (v) => context.read<SettingsCubit>().setCacheSizeLimit(v.round()),
                ),
              ),
              ListTile(
                title: const Text('Clear cache'),
                subtitle: const Text('Remove all cached data'),
                trailing: const Icon(Icons.delete_outline),
                onTap: () => _confirmClearCache(context),
              ),

              const Divider(height: 32),
              _SectionHeader(title: 'About'),
              const ListTile(
                title: Text('Version'),
                subtitle: Text('1.1.0'),
              ),
              ListTile(
                title: const Text('License'),
                subtitle: const Text('GPL-3.0'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context),
              ),
              ListTile(
                title: const Text('Source code'),
                subtitle: const Text('GitHub'),
                trailing: const Icon(Icons.open_in_new),
                onTap: () {}, // TODO: Open GitHub
              ),
            ],
          ),
        );
      },
    );
  }

  String _getBackendName(String backend) {
    switch (backend) {
      case 'mediaKit':
        return 'MediaKit (FFmpeg)';
      case 'audioCore':
        return 'AudioCore (Native)';
      default:
        return backend;
    }
  }

  String _getThemeName(String theme) {
    switch (theme) {
      case 'system':
        return 'Follow system';
      case 'light':
        return 'Light';
      case 'dark':
        return 'Dark';
      default:
        return theme;
    }
  }

  Color _getAccentColor(String color) {
    switch (color) {
      case 'blue':
        return Colors.blue;
      case 'purple':
        return Colors.purple;
      case 'pink':
        return Colors.pink;
      case 'red':
        return Colors.red;
      case 'orange':
        return Colors.orange;
      case 'green':
        return Colors.green;
      case 'teal':
        return Colors.teal;
      default:
        return Colors.blue;
    }
  }

  void _showBackendSelector(BuildContext context, SettingsState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Audio Backend'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              title: const Text('MediaKit (FFmpeg)'),
              subtitle: const Text('Full format support, recommended'),
              value: 'mediaKit',
              groupValue: state.audioBackend,
              onChanged: (v) {
                context.read<SettingsCubit>().setAudioBackend(v!);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile<String>(
              title: const Text('AudioCore (Native)'),
              subtitle: const Text('MP3/FLAC/WAV only, lightweight'),
              value: 'audioCore',
              groupValue: state.audioBackend,
              onChanged: (v) {
                context.read<SettingsCubit>().setAudioBackend(v!);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showThemeSelector(BuildContext context, SettingsState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Theme'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile<String>(
              title: const Text('Follow system'),
              value: 'system',
              groupValue: state.themeMode,
              onChanged: (v) {
                context.read<SettingsCubit>().setThemeMode(v!);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile<String>(
              title: const Text('Light'),
              value: 'light',
              groupValue: state.themeMode,
              onChanged: (v) {
                context.read<SettingsCubit>().setThemeMode(v!);
                Navigator.pop(ctx);
              },
            ),
            RadioListTile<String>(
              title: const Text('Dark'),
              value: 'dark',
              groupValue: state.themeMode,
              onChanged: (v) {
                context.read<SettingsCubit>().setThemeMode(v!);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showAccentColorSelector(BuildContext context, SettingsState state) {
    final colors = ['blue', 'purple', 'pink', 'red', 'orange', 'green', 'teal'];
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Accent Color'),
        content: Wrap(
          spacing: 16,
          runSpacing: 16,
          children: colors.map((c) => InkWell(
            onTap: () {
              context.read<SettingsCubit>().setAccentColor(c);
              Navigator.pop(ctx);
            },
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _getAccentColor(c),
                shape: BoxShape.circle,
                border: state.accentColor == c 
                  ? Border.all(color: Colors.white, width: 3)
                  : null,
              ),
            ),
          )).toList(),
        ),
      ),
    );
  }

  void _showFolderSelector(BuildContext context, SettingsState state) {
    // TODO: Implement folder selection
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Folder selection coming soon')),
    );
  }

  void _selectCacheDir(BuildContext context) {
    // TODO: Implement directory picker
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Directory picker coming soon')),
    );
  }

  void _confirmClearCache(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear cache'),
        content: const Text('This will remove all cached songs and images. Continue?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Cache cleared')),
              );
            },
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _UserSection extends StatelessWidget {
  final SettingsState state;
  const _UserSection({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.isLoggedIn) {
      return Card(
        margin: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundImage: state.userAvatar.isNotEmpty 
                  ? NetworkImage(state.userAvatar)
                  : null,
                child: state.userAvatar.isEmpty 
                  ? const Icon(Icons.person, size: 32)
                  : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.userName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Logged in',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: () => context.read<SettingsCubit>().logout(),
                tooltip: 'Logout',
              ),
            ],
          ),
        ),
      );
    } else {
      return Card(
        margin: const EdgeInsets.all(16),
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginPage()),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 32,
                  child: Icon(Icons.person_outline, size: 32),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Not logged in',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Login to sync your playlists',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      );
    }
  }
}

class _BackendInfoCard extends StatelessWidget {
  final String backend;
  const _BackendInfoCard({required this.backend});

  @override
  Widget build(BuildContext context) {
    if (backend == 'audioCore') {
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.info_outline, size: 16, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text('AudioCore supports:', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: 4),
              Text('MP3, FLAC, WAV (native decoders)', style: Theme.of(context).textTheme.bodySmall),
              Text('For other formats, use MediaKit backend', style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              )),
            ],
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}