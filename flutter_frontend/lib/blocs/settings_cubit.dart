import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:equatable/equatable.dart';

part 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  final SharedPreferences _prefs;

  SettingsCubit(this._prefs) : super(SettingsState.defaults()) {
    _loadSettings();
  }

  void _loadSettings() {
    final state = SettingsState(
      // Player settings
      autoPlay: _prefs.getBool('autoPlay') ?? false,
      rememberLastTrack: _prefs.getBool('rememberLastTrack') ?? true,
      fadeEnabled: _prefs.getBool('fadeEnabled') ?? true,
      fadeDuration: _prefs.getInt('fadeDuration') ?? 200,
      volume: _prefs.getDouble('volume') ?? 1.0,
      loudnessNormalization: _prefs.getBool('loudnessNormalization') ?? false,
      
      // Audio backend
      audioBackend: _prefs.getString('audioBackend') ?? 'mediaKit',
      
      // Media settings
      systemMediaControls: _prefs.getBool('systemMediaControls') ?? true,
      
      // Library settings
      scanDirs: _prefs.getStringList('scanDirs') ?? [],
      
      // Theme settings
      themeMode: _prefs.getString('themeMode') ?? 'system',
      accentColor: _prefs.getString('accentColor') ?? 'blue',
      
      // Lyric settings
      showTranslation: _prefs.getBool('showTranslation') ?? true,
      showRomanization: _prefs.getBool('showRomanization') ?? false,
      
      // Cache settings
      cacheDir: _prefs.getString('cacheDir') ?? '',
      cacheSizeLimit: _prefs.getInt('cacheSizeLimit') ?? 10,
      
      // Login status
      isLoggedIn: _prefs.getBool('isLoggedIn') ?? false,
      userId: _prefs.getString('userId') ?? '',
      userName: _prefs.getString('userName') ?? '',
      userAvatar: _prefs.getString('userAvatar') ?? '',
    );
    emit(state);
  }

  // Player settings
  void setAutoPlay(bool value) {
    _prefs.setBool('autoPlay', value);
    emit(state.copyWith(autoPlay: value));
  }

  void setRememberLastTrack(bool value) {
    _prefs.setBool('rememberLastTrack', value);
    emit(state.copyWith(rememberLastTrack: value));
  }

  void setFadeEnabled(bool value) {
    _prefs.setBool('fadeEnabled', value);
    emit(state.copyWith(fadeEnabled: value));
  }

  void setFadeDuration(int value) {
    _prefs.setInt('fadeDuration', value);
    emit(state.copyWith(fadeDuration: value));
  }

  void setVolume(double value) {
    _prefs.setDouble('volume', value);
    emit(state.copyWith(volume: value));
  }

  void setLoudnessNormalization(bool value) {
    _prefs.setBool('loudnessNormalization', value);
    emit(state.copyWith(loudnessNormalization: value));
  }

  // Audio backend
  void setAudioBackend(String value) {
    _prefs.setString('audioBackend', value);
    emit(state.copyWith(audioBackend: value));
  }

  // Media settings
  void setSystemMediaControls(bool value) {
    _prefs.setBool('systemMediaControls', value);
    emit(state.copyWith(systemMediaControls: value));
  }

  // Library settings
  void setScanDirs(List<String> value) {
    _prefs.setStringList('scanDirs', value);
    emit(state.copyWith(scanDirs: value));
  }

  // Theme settings
  void setThemeMode(String value) {
    _prefs.setString('themeMode', value);
    emit(state.copyWith(themeMode: value));
  }

  void setAccentColor(String value) {
    _prefs.setString('accentColor', value);
    emit(state.copyWith(accentColor: value));
  }

  // Lyric settings
  void setShowTranslation(bool value) {
    _prefs.setBool('showTranslation', value);
    emit(state.copyWith(showTranslation: value));
  }

  void setShowRomanization(bool value) {
    _prefs.setBool('showRomanization', value);
    emit(state.copyWith(showRomanization: value));
  }

  // Cache settings
  void setCacheDir(String value) {
    _prefs.setString('cacheDir', value);
    emit(state.copyWith(cacheDir: value));
  }

  void setCacheSizeLimit(int value) {
    _prefs.setInt('cacheSizeLimit', value);
    emit(state.copyWith(cacheSizeLimit: value));
  }

  // Login
  void setLoggedIn(bool value, {String? userId, String? userName, String? userAvatar}) {
    _prefs.setBool('isLoggedIn', value);
    if (userId != null) _prefs.setString('userId', userId);
    if (userName != null) _prefs.setString('userName', userName);
    if (userAvatar != null) _prefs.setString('userAvatar', userAvatar);
    emit(state.copyWith(
      isLoggedIn: value,
      userId: userId ?? state.userId,
      userName: userName ?? state.userName,
      userAvatar: userAvatar ?? state.userAvatar,
    ));
  }

  void logout() {
    _prefs.setBool('isLoggedIn', false);
    _prefs.setString('userId', '');
    _prefs.setString('userName', '');
    _prefs.setString('userAvatar', '');
    emit(state.copyWith(
      isLoggedIn: false,
      userId: '',
      userName: '',
      userAvatar: '',
    ));
  }

  void clearCache() {
    _prefs.clear();
    emit(SettingsState.defaults());
  }
}