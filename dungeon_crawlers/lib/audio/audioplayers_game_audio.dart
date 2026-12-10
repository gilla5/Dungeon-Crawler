import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'game_audio.dart';

/// The [GameAudio] that plays through the device, with the audioplayers
/// plugin. This is the only file that knows the plugin exists, and only
/// `main` makes one of these: a test that made one would fail, because
/// there is no plugin for a player to talk to there, and the failure is
/// reported where no `try` can catch it.
///
/// Every sound is loaded once, in [init], into players that stay ready:
/// asking a player to load its file each time it plays is slow enough to
/// hear. On Android they are low-latency players, which play through a
/// `SoundPool`, and several things here are as they are because of how
/// that behaves:
///
/// * A player that has played once still counts as playing, because a
///   `SoundPool` never says a sound has ended. It has to be stopped before
///   it will start again.
/// * Stopping a player in the default release mode unloads its sound, so
///   every player is given another.
/// * A player asks the device where it has got to on every frame for as
///   long as it counts as playing, which here is for ever. No player is
///   given the means to.
/// * Each player would ask for the audio focus as it starts and take it
///   from the others, so the first blow would silence the ambience. The
///   focus is given up for all of them before any is made.
class AudioplayersGameAudio implements GameAudio {
  /// One place in the device's temporary files for all runs of the app.
  /// Left to itself the plugin copies the sounds to a new place each run
  /// and never clears the old ones away.
  final AudioCache _cache = AudioCache(
    prefix: 'assets/audio/',
    cacheId: 'dungeon_crawlers_sfx',
  );

  final Map<Sfx, List<AudioPlayer>> _voices = {};

  /// Which of a sound's players plays it next. They take turns, so that as
  /// many copies can be heard together as the sound has voices.
  final Map<Sfx, int> _next = {};

  /// The last thing each player was asked to do. What it is asked next
  /// waits for that: two orders given at once would otherwise reach the
  /// device mixed together, a stop in the middle of a start.
  final Map<AudioPlayer, Future<void>> _busy = {};

  AudioPlayer? _ambience;

  /// The volume the ambience should be looping at, or null if it should
  /// not be playing.
  double? _ambienceVolume;

  bool _ready = false;
  bool _paused = false;

  @override
  Future<void> init() async {
    if (_ready) return;
    try {
      // Before any player is made: Android gives each player the setting
      // that is in force as it is made.
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      // The ambience first. It is the one sound that may already have been
      // asked for.
      final ambience = await _prepare(ambienceFile, ReleaseMode.loop);
      _ambience = ambience;
      for (final sfx in Sfx.values) {
        _voices[sfx] = [
          for (var i = 0; i < sfx.voices; i++)
            await _prepare(sfx.file, ReleaseMode.stop),
        ];
      }
      _ready = true;
      _syncAmbience();
    } catch (error) {
      // No sound, then. The game is the same without it.
      debugPrint('Audio disabled: $error');
    }
  }

  Future<AudioPlayer> _prepare(String file, ReleaseMode releaseMode) async {
    final player = AudioPlayer()
      ..audioCache = _cache
      ..positionUpdater = null;
    await player.setPlayerMode(PlayerMode.lowLatency);
    await player.setReleaseMode(releaseMode);
    // Completes when the device has the sound loaded.
    await player.setSource(AssetSource(file));
    return player;
  }

  @override
  void play(Sfx sfx, double volume) {
    final players = _voices[sfx];
    if (!_ready || _paused || players == null || players.isEmpty) return;
    final turn = _next[sfx] ?? 0;
    _next[sfx] = (turn + 1) % players.length;
    final player = players[turn];
    _order(player, () async {
      // In the background by the time its turn came.
      if (_paused) return;
      await player.stop();
      await player.setVolume(_unit(volume));
      await player.resume();
    });
  }

  @override
  void loopAmbience(double volume) {
    _ambienceVolume = volume;
    _syncAmbience();
  }

  @override
  void stopAmbience() {
    _ambienceVolume = null;
    _syncAmbience();
  }

  @override
  void pauseAll() {
    _paused = true;
    final ambience = _ambience;
    if (ambience != null) _order(ambience, ambience.pause);
    // An effect lasts a second or two at most, but that is a second or two
    // of noise from a pocket.
    for (final players in _voices.values) {
      for (final player in players) {
        if (_busy.containsKey(player)) _order(player, player.stop);
      }
    }
  }

  @override
  void resumeAll() {
    _paused = false;
    _syncAmbience();
  }

  /// Has the ambience player do what [_ambienceVolume] says, once there is
  /// a player and unless everything is paused.
  void _syncAmbience() {
    final player = _ambience;
    if (!_ready || _paused || player == null) return;
    _order(player, () async {
      // What is wanted now, which may not be what was wanted when this
      // was asked for.
      final volume = _ambienceVolume;
      if (_paused) return;
      if (volume == null) {
        await player.stop();
      } else {
        await player.setVolume(_unit(volume));
        // Does nothing to a loop that is already playing.
        await player.resume();
      }
    });
  }

  /// Has [player] do [action] once it has finished what it was last asked
  /// to do. Nothing waits for it and nothing it throws gets out: sound
  /// must never be what breaks the game.
  void _order(AudioPlayer player, Future<void> Function() action) {
    final before = _busy[player] ?? Future<void>.value();
    _busy[player] = before.then((_) async {
      try {
        await action();
      } catch (_) {
        // That sound is lost.
      }
    });
  }

  static double _unit(double volume) => volume.clamp(0.0, 1.0).toDouble();
}
