/// Keeps one sound from being started many times at once.
///
/// One swing can land on several enemies in the same frame, and each of
/// them reports its own hit. Played together, the copies do not sound like
/// several blows: they sound like one, louder and harsher. So a sound that
/// has just started is not started again until its gap has passed.
///
/// It has no clock of its own. Whoever asks says what time it is, in
/// seconds on any clock that only moves forward.
class SoundRateLimit<T> {
  final Map<T, double> _lastStart = {};

  /// Whether [sound] may start at time [now], given that it must not start
  /// twice within [gap] seconds. Saying yes counts as the start; a sound
  /// that is refused does not put off the next one.
  bool allows(T sound, {required double now, required double gap}) {
    final last = _lastStart[sound];
    // A clock that has gone backwards is a new clock: nothing is known of
    // when the sound last started on it.
    if (last != null && now >= last && now - last < gap) return false;
    _lastStart[sound] = now;
    return true;
  }
}
