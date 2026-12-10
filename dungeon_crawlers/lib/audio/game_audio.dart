/// The game's sound, apart from whatever makes it: which sounds there are,
/// how loud each is asked for, and when one is not played at all. Plain
/// Dart with no engine and no plugin in it, so that every rule here can be
/// tested where no sound can be made.
library;

import '../settings/game_settings_model.dart';
import 'sound_mix.dart';
import 'sound_rate_limit.dart';

/// The sound effects, each with the file it is under `assets/audio/`.
///
/// The files are made by `tool/gen_sfx.py`.
enum Sfx {
  /// The hero's attack starts.
  swordSwing('sword_swing.wav', voices: 3, gap: 0.1),

  /// The hero's blow lands on an enemy or the boss.
  hit('hit.wav', voices: 3, gap: 0.08),

  /// An enemy or the boss dies.
  enemyDeath('enemy_death.wav', voices: 2, gap: 0.08),

  /// The hero takes damage, guarded or not.
  playerHurt('player_hurt.wav', voices: 2, gap: 0.15),

  /// The hero picks something up.
  pickup('pickup.wav', voices: 2, gap: 0.05),

  /// The hero gains a level.
  levelUp('level_up.wav', gap: 0.5),

  /// The boss's slam comes down.
  bossSlam('boss_slam.wav', voices: 2, gap: 0.3),

  /// The run is won.
  victory('victory.wav'),

  /// The hero is dead.
  defeat('defeat.wav');

  const Sfx(this.file, {this.voices = 1, this.gap = 0});

  /// The file's name in `assets/audio/`.
  final String file;

  /// How many copies of the sound may be heard at once.
  final int voices;

  /// The least time between two starts of the sound, in seconds. A second
  /// start sooner than that is dropped: see [SoundRateLimit].
  final double gap;
}

/// The loop that plays under a dungeon, in `assets/audio/`.
const String ambienceFile = 'ambience_loop.wav';

/// Whatever makes the sound: the device's audio, or nothing. The game
/// reaches it through [GameSounds] and nothing else, so that only `main`
/// has to know there is a plugin, and no test ever reaches one.
///
/// Nothing here may throw, and nothing here is waited for: a sound that
/// cannot be played is not played, and the game goes on.
abstract interface class GameAudio {
  /// Gets ready to play. What is asked for before this has finished is
  /// dropped, except that the ambience starts once it has, if it was asked
  /// for meanwhile and not stopped again.
  Future<void> init();

  /// Plays [sfx] once at [volume], which is above 0 and at most 1.
  void play(Sfx sfx, double volume);

  /// Plays the ambience loop at [volume], above 0 and at most 1, until
  /// [stopAmbience]. If it is already playing, only its volume changes.
  void loopAmbience(double volume);

  void stopAmbience();

  /// Silences everything, because the app has gone to the background.
  /// The ambience keeps its place.
  void pauseAll();

  /// Undoes [pauseAll]: the ambience carries on if it was looping.
  void resumeAll();
}

/// A [GameAudio] that makes no sound: what the game has until `main` gives
/// it a real one.
class SilentAudio implements GameAudio {
  const SilentAudio();

  @override
  Future<void> init() async {}

  @override
  void play(Sfx sfx, double volume) {}

  @override
  void loopAmbience(double volume) {}

  @override
  void stopAmbience() {}

  @override
  void pauseAll() {}

  @override
  void resumeAll() {}
}

/// What the game asks for sound through. It turns "this happened" into
/// what the [device] should play and how loud, by the rules of [SoundMix]
/// and [SoundRateLimit], and holds the device to them:
///
/// * an effect plays at the volume the settings give, and not at all if
///   that is 0;
/// * the same effect does not start twice within its [Sfx.gap];
/// * the ambience follows the settings as they change, and is stopped, not
///   turned down to nothing, when they silence it;
/// * while the app is in the background nothing plays.
///
/// Nothing here throws, whatever the device does.
class GameSounds {
  /// [settings] are the volume settings to start with; [applySettings]
  /// gives later ones. [clock] says what time it is, in seconds, for the
  /// gaps between sounds: real time since this was made, unless given.
  GameSounds(
    this.device, {
    this._settings = const GameSettings(),
    double Function()? clock,
  }) : _clock = clock ?? _realTime();

  final GameAudio device;

  GameSettings _settings;
  final double Function() _clock;
  final SoundRateLimit<Sfx> _limit = SoundRateLimit<Sfx>();

  /// Who last asked for the ambience and has not stopped it, or null.
  Object? _ambienceOwner;

  /// The volume the device was last told to loop the ambience at, or null
  /// if it was last told to stop, or has been told nothing.
  double? _ambienceTold;

  bool _suspended = false;

  static double Function() _realTime() {
    final watch = Stopwatch()..start();
    return () => watch.elapsedMicroseconds / Duration.microsecondsPerSecond;
  }

  /// Plays [sfx], because what it is the sound of has just happened.
  void play(Sfx sfx) {
    if (_suspended) return;
    final volume = SoundMix.effects(_settings);
    if (volume <= 0) return;
    if (!_limit.allows(sfx, now: _clock(), gap: sfx.gap)) return;
    _tell(() => device.play(sfx, volume));
  }

  /// Plays [sfx] as it would sound under [settings], which need not be the
  /// ones in force: the settings dialog lets the player hear a volume
  /// before saving it. Asked for by hand, so no gap applies.
  void preview(Sfx sfx, GameSettings settings) {
    if (_suspended) return;
    final volume = SoundMix.effects(settings);
    if (volume <= 0) return;
    _tell(() => device.play(sfx, volume));
  }

  /// Takes on new volume settings. The ambience changes at once; effects
  /// use them from the next one on.
  void applySettings(GameSettings settings) {
    _settings = settings;
    _syncAmbience();
  }

  /// Starts the ambience for [owner], whoever is playing a dungeon. It
  /// plays until that same owner stops it.
  void startAmbience(Object owner) {
    _ambienceOwner = owner;
    _syncAmbience();
  }

  /// Stops the ambience [owner] started. Ignored if someone else has
  /// started it since: a game page is torn down a moment after the screen
  /// that replaces it is shown, and must not silence the game begun from
  /// there in that moment.
  void stopAmbience(Object owner) {
    if (!identical(_ambienceOwner, owner)) return;
    _ambienceOwner = null;
    _syncAmbience();
  }

  /// The app has gone to the background: everything falls silent, and
  /// whatever asks for sound until [resume] is not heard.
  void suspend() {
    if (_suspended) return;
    _suspended = true;
    _tell(device.pauseAll);
  }

  /// The app is back. The ambience carries on if it should be playing.
  void resume() {
    if (!_suspended) return;
    _suspended = false;
    _tell(device.resumeAll);
    // Whatever changed while nothing could be heard.
    _syncAmbience();
  }

  /// The volume the ambience should be looping at right now, or null if it
  /// should not be playing.
  double? get _ambienceWanted {
    if (_ambienceOwner == null) return null;
    final volume = SoundMix.ambience(_settings);
    return volume > 0 ? volume : null;
  }

  /// Tells the device what the ambience should be doing, if that is not
  /// what it was last told.
  void _syncAmbience() {
    if (_suspended) return;
    final wanted = _ambienceWanted;
    if (wanted == _ambienceTold) return;
    _ambienceTold = wanted;
    if (wanted == null) {
      _tell(device.stopAmbience);
    } else {
      _tell(() => device.loopAmbience(wanted));
    }
  }

  void _tell(void Function() order) {
    try {
      order();
    } catch (_) {
      // Sound that fails is silence. The game goes on.
    }
  }
}

/// The sound the game uses. It is silent until `main` replaces it with one
/// that plays through the device: tests do not run `main`, so no test
/// reaches the audio plugin.
GameSounds gameSounds = GameSounds(const SilentAudio());
