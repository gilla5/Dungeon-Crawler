import 'package:dungeon_crawlers/audio/game_audio.dart';

/// A [GameAudio] that makes no sound and writes down what it was asked for,
/// so a test can say what the player would have heard.
class RecordingAudio implements GameAudio {
  /// How many times [init] was called.
  int inits = 0;

  /// Every effect asked for, oldest first, with the volume asked for.
  final List<({Sfx sfx, double volume})> played = [];

  /// Every order about the ambience and every pause and resume, oldest
  /// first: `loop 0.28`, `stop`, `pause`, `resume`.
  final List<String> orders = [];

  /// The volume the ambience is looping at, or null while it is stopped.
  double? ambience;

  /// Whether everything is silenced, as while the app is in the background.
  bool paused = false;

  /// The effects asked for, oldest first.
  List<Sfx> get sounds => [for (final one in played) one.sfx];

  /// How many times [sfx] was asked for.
  int count(Sfx sfx) => played.where((one) => one.sfx == sfx).length;

  /// Whether the ambience could be heard right now.
  bool get ambienceHeard => ambience != null && !paused;

  @override
  Future<void> init() async {
    inits++;
  }

  @override
  void play(Sfx sfx, double volume) {
    played.add((sfx: sfx, volume: volume));
  }

  @override
  void loopAmbience(double volume) {
    ambience = volume;
    orders.add('loop ${volume.toStringAsFixed(2)}');
  }

  @override
  void stopAmbience() {
    ambience = null;
    orders.add('stop');
  }

  @override
  void pauseAll() {
    paused = true;
    orders.add('pause');
  }

  @override
  void resumeAll() {
    paused = false;
    orders.add('resume');
  }
}
