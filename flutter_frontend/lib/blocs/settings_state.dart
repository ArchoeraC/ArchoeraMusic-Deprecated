part of 'settings_cubit.dart';

class SettingsState extends Equatable {
  // Player settings
  final bool autoPlay;
  final bool rememberLastTrack;
  final bool fadeEnabled;
  final int fadeDuration;
  final double volume;
  final bool loudnessNormalization;

  // Audio backend
  final String audioBackend;

  // Media settings
  final bool systemMediaControls;

  // Library settings
  final List<String> scanDirs;

  // Theme settings
  final String themeMode;
  final String accentColor;

  // Lyric settings
  final bool showTranslation;
  final bool showRomanization;

  // Cache settings
  final String cacheDir;
  final int cacheSizeLimit;

  // Login status
  final bool isLoggedIn;
  final String userId;
  final String userName;
  final String userAvatar;

  const SettingsState({
    required this.autoPlay,
    required this.rememberLastTrack,
    required this.fadeEnabled,
    required this.fadeDuration,
    required this.volume,
    required this.loudnessNormalization,
    required this.audioBackend,
    required this.systemMediaControls,
    required this.scanDirs,
    required this.themeMode,
    required this.accentColor,
    required this.showTranslation,
    required this.showRomanization,
    required this.cacheDir,
    required this.cacheSizeLimit,
    required this.isLoggedIn,
    required this.userId,
    required this.userName,
    required this.userAvatar,
  });

  factory SettingsState.defaults() => const SettingsState(
    autoPlay: false,
    rememberLastTrack: true,
    fadeEnabled: true,
    fadeDuration: 200,
    volume: 1.0,
    loudnessNormalization: false,
    audioBackend: 'mediaKit',
    systemMediaControls: true,
    scanDirs: [],
    themeMode: 'system',
    accentColor: 'blue',
    showTranslation: true,
    showRomanization: false,
    cacheDir: '',
    cacheSizeLimit: 10,
    isLoggedIn: false,
    userId: '',
    userName: '',
    userAvatar: '',
  );

  SettingsState copyWith({
    bool? autoPlay,
    bool? rememberLastTrack,
    bool? fadeEnabled,
    int? fadeDuration,
    double? volume,
    bool? loudnessNormalization,
    String? audioBackend,
    bool? systemMediaControls,
    List<String>? scanDirs,
    String? themeMode,
    String? accentColor,
    bool? showTranslation,
    bool? showRomanization,
    String? cacheDir,
    int? cacheSizeLimit,
    bool? isLoggedIn,
    String? userId,
    String? userName,
    String? userAvatar,
  }) {
    return SettingsState(
      autoPlay: autoPlay ?? this.autoPlay,
      rememberLastTrack: rememberLastTrack ?? this.rememberLastTrack,
      fadeEnabled: fadeEnabled ?? this.fadeEnabled,
      fadeDuration: fadeDuration ?? this.fadeDuration,
      volume: volume ?? this.volume,
      loudnessNormalization: loudnessNormalization ?? this.loudnessNormalization,
      audioBackend: audioBackend ?? this.audioBackend,
      systemMediaControls: systemMediaControls ?? this.systemMediaControls,
      scanDirs: scanDirs ?? this.scanDirs,
      themeMode: themeMode ?? this.themeMode,
      accentColor: accentColor ?? this.accentColor,
      showTranslation: showTranslation ?? this.showTranslation,
      showRomanization: showRomanization ?? this.showRomanization,
      cacheDir: cacheDir ?? this.cacheDir,
      cacheSizeLimit: cacheSizeLimit ?? this.cacheSizeLimit,
      isLoggedIn: isLoggedIn ?? this.isLoggedIn,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userAvatar: userAvatar ?? this.userAvatar,
    );
  }

  @override
  List<Object?> get props => [
    autoPlay, rememberLastTrack, fadeEnabled, fadeDuration, volume,
    loudnessNormalization, audioBackend, systemMediaControls, scanDirs,
    themeMode, accentColor, showTranslation, showRomanization,
    cacheDir, cacheSizeLimit, isLoggedIn, userId, userName, userAvatar,
  ];
}