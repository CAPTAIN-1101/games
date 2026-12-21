import 'package:audioplayers/audioplayers.dart';
import 'package:get/get.dart';

import 'storage_service.dart';

/// Music + sound effects.
///
/// Web autoplay rules: music is never started from [init]. It only begins
/// when [startMusic] is called from a user gesture (the title-screen tap),
/// which satisfies browser unlock policies. Every method is wrapped in
/// try/catch and never throws, so a missing asset or blocked audio context
/// can never break a game.
class AudioService extends GetxService {
  final RxBool muted = false.obs;
  final RxDouble musicVolume = 0.5.obs;
  final RxDouble sfxVolume = 0.8.obs;

  AudioPlayer? _musicPlayer;
  AudioPlayer? _voicePlayer;
  final List<AudioPlayer> _sfxPool = <AudioPlayer>[];
  int _sfxIndex = 0;
  bool _musicPlaying = false;
  bool _musicWanted = false;

  static const String _kMuted = 'audio_muted';
  static const String _kMusicVolume = 'audio_music_volume';
  static const String _kSfxVolume = 'audio_sfx_volume';

  StorageService? get _storage {
    try {
      return Get.isRegistered<StorageService>()
          ? Get.find<StorageService>()
          : null;
    } catch (_) {
      return null;
    }
  }

  Future<AudioService> init() async {
    try {
      final storage = _storage;
      if (storage != null) {
        muted.value = storage.getBool(_kMuted);
        musicVolume.value =
            storage.getDouble(_kMusicVolume, fallback: 0.5).clamp(0.0, 1.0);
        sfxVolume.value =
            storage.getDouble(_kSfxVolume, fallback: 0.8).clamp(0.0, 1.0);
      }
    } catch (_) {}
    return this;
  }

  double get _effectiveMusicVolume => muted.value ? 0 : musicVolume.value;
  double get _effectiveSfxVolume => muted.value ? 0 : sfxVolume.value;

  AudioPlayer _music() => _musicPlayer ??= AudioPlayer();

  AudioPlayer _voice() => _voicePlayer ??= AudioPlayer();

  AudioPlayer _nextSfxPlayer() {
    while (_sfxPool.length < 4) {
      _sfxPool.add(AudioPlayer());
    }
    final player = _sfxPool[_sfxIndex % _sfxPool.length];
    _sfxIndex = (_sfxIndex + 1) % _sfxPool.length;
    return player;
  }

  /// Plays `assets/audio/<name>.wav` on the next player in the pool.
  Future<void> playSfx(String name) async {
    if (muted.value || sfxVolume.value <= 0) return;
    try {
      final player = _nextSfxPlayer();
      await player.stop();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(_effectiveSfxVolume);
      await player.play(AssetSource('audio/$name.wav'));
    } catch (_) {}
  }

  /// Plays the unique catchphrase voice clip for character [id]
  /// (`assets/audio/char_<id>.wav` or situational `char_<id>_<kind>.wav`)
  /// on a dedicated voice channel so gameplay SFX never cut it off, and
  /// tapping another character cleanly replaces it.
  Future<void> playCharacterVoice(String id, {String? kind}) async {
    if (muted.value || sfxVolume.value <= 0) return;
    final assetPath = kind == null || kind == 'select'
        ? 'audio/char_$id.wav'
        : 'audio/char_${id}_$kind.wav';
    try {
      final player = _voice();
      await player.stop();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(_effectiveSfxVolume);
      await player.play(AssetSource(assetPath));
    } catch (_) {
      if (kind != null && kind != 'select') {
        try {
          final player = _voice();
          await player.stop();
          await player.play(AssetSource('audio/char_$id.wav'));
          return;
        } catch (_) {}
      }
      await playSfx('select');
    }
  }

  /// Starts (or resumes) the looping background music. Call this from a
  /// user gesture so web audio unlock succeeds.
  Future<void> startMusic() async {
    _musicWanted = true;
    try {
      final player = _music();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(_effectiveMusicVolume);
      if (!_musicPlaying) {
        await player.play(AssetSource('audio/music_loop.wav'));
        _musicPlaying = true;
      }
    } catch (_) {
      _musicPlaying = false;
    }
  }

  Future<void> stopMusic() async {
    _musicWanted = false;
    try {
      await _musicPlayer?.stop();
    } catch (_) {}
    _musicPlaying = false;
  }

  void setMusicVolume(double value) {
    musicVolume.value = value.clamp(0.0, 1.0);
    _storage?.setDouble(_kMusicVolume, musicVolume.value);
    _applyMusicVolume();
  }

  void setSfxVolume(double value) {
    sfxVolume.value = value.clamp(0.0, 1.0);
    _storage?.setDouble(_kSfxVolume, sfxVolume.value);
    _voicePlayer?.setVolume(_effectiveSfxVolume);
  }

  void toggleMute() {
    muted.value = !muted.value;
    _storage?.setBool(_kMuted, muted.value);
    _applyMusicVolume();
    _voicePlayer?.setVolume(_effectiveSfxVolume);
    if (!muted.value && _musicWanted && !_musicPlaying) {
      startMusic();
    }
  }

  Future<void> _applyMusicVolume() async {
    try {
      await _musicPlayer?.setVolume(_effectiveMusicVolume);
    } catch (_) {}
  }

  @override
  void onClose() {
    try {
      _musicPlayer?.dispose();
      _voicePlayer?.dispose();
      for (final player in _sfxPool) {
        player.dispose();
      }
    } catch (_) {}
    super.onClose();
  }
}
