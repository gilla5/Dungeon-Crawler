import 'dart:async';

import 'package:flutter/foundation.dart';

/// What the line under the health bar says, and for how long: a pickup, a
/// kill, a level gained, the boss's mood. Each line has [shownFor], then
/// the line waiting behind it, if any, and then the line is empty.
class HudMessages extends ChangeNotifier {
  /// [mayGoOn] says whether a line still waiting its turn may be shown. A
  /// run that has ended is told nothing more.
  HudMessages({required this.mayGoOn});

  static const shownFor = Duration(seconds: 2);

  final bool Function() mayGoOn;

  String? _current;
  Timer? _timer;

  /// A line waiting for the one on screen to have had its time: the level
  /// the boss's death was worth, behind the news that the exit is open. It
  /// is kept here and not in the timer so that a line shown meanwhile puts
  /// it off and does not lose it. The boss always leaves a potion where the
  /// hero is standing, and 'Picked up Health Potion' would otherwise be the
  /// last the player heard of the largest award there is.
  String? _waiting;

  /// The line on screen, or null when there is none.
  String? get current => _current;

  /// Shows [message] for [shownFor], and then [followedBy] for as long if
  /// there is one. A line shown meanwhile takes the place of [message] only:
  /// what was to follow comes after it instead.
  void show(String message, {String? followedBy}) {
    _timer?.cancel();
    if (followedBy != null) _waiting = followedBy;
    _current = message;
    notifyListeners();
    _timer = Timer(shownFor, _onShownLongEnough);
  }

  void _onShownLongEnough() {
    final next = _waiting;
    _waiting = null;
    if (next != null && mayGoOn()) {
      show(next);
    } else {
      _current = null;
      notifyListeners();
    }
  }

  /// Forgets the line waiting its turn, if there is one. The line on screen
  /// stays for the rest of its time.
  void dropWaiting() => _waiting = null;

  /// Empties the line at once and forgets what was waiting.
  void clear() {
    _timer?.cancel();
    _waiting = null;
    _current = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
