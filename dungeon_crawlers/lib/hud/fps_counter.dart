import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Shows how many frames a second the app is drawing, updated once a second.
class FpsCounter extends StatefulWidget {
  const FpsCounter({super.key});

  @override
  State<FpsCounter> createState() => _FpsCounterState();
}

class _FpsCounterState extends State<FpsCounter>
    with SingleTickerProviderStateMixin {
  static const _window = Duration(seconds: 1);

  late final Ticker _ticker;
  Duration? _windowStart;
  int _framesInWindow = 0;
  int? _fps;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onFrame)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _onFrame(Duration elapsed) {
    final windowStart = _windowStart;
    if (windowStart == null) {
      // The first frame only marks where counting starts.
      _windowStart = elapsed;
      return;
    }
    _framesInWindow++;
    final measured = elapsed - windowStart;
    if (measured < _window) return;

    final fps =
        _framesInWindow *
        Duration.microsecondsPerSecond /
        measured.inMicroseconds;
    _framesInWindow = 0;
    _windowStart = elapsed;
    setState(() => _fps = fps.round());
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '${_fps ?? '--'} FPS',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
