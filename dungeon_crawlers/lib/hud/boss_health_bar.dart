import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../enemies/boss_status.dart';

/// The boss's name and life, on screen for as long as its fight is on.
///
/// It listens to [status] itself, so a blow on the boss redraws this bar
/// and nothing else: not the page, and not the game under it. It takes no
/// touches, which pass through to the game.
///
/// Where it goes depends on the screen. On a wide one it sits at the top
/// right, level with the buttons. A narrow one has no room there beside the
/// level's name, so it goes across the middle, under the hero's health and
/// the line of messages below that.
class BossHealthBar extends StatelessWidget {
  const BossHealthBar({required this.status, super.key});

  /// How the fight stands, or null while there is none to show: the level
  /// has no boss, the boss has not noticed the hero, or it is dead.
  final ValueListenable<BossStatus?> status;

  /// The margin the rest of the page's HUD keeps from the screen's edges.
  static const double _margin = 12;

  /// How far from the left margin the top row of the HUD can reach: four
  /// buttons of 48, a gap of 4 and a level name of at most 160, and then a
  /// gap of 12 before this bar.
  static const double _topRowWidth = 4 * 48 + 4 + 160 + 12;

  /// The bar is never wider than this, and goes beside the top row only
  /// when it can be at least [_leastBeside] wide there.
  static const double _widest = 280;
  static const double _leastBeside = 200;

  /// How far down the bar starts: centred on the 48-pixel row of buttons,
  /// or clear of the health panel and the message under it, which end
  /// about 140 below the top margin now that the panel has the experience
  /// bar and the attack line in it.
  static const double _topBesideButtons = 5;
  static const double _topBelowMessages = 146;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(_margin),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final beside = constraints.maxWidth - _topRowWidth;
              final wide = beside >= _leastBeside;
              return Align(
                alignment: wide ? Alignment.topRight : Alignment.topCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                    top: wide ? _topBesideButtons : _topBelowMessages,
                  ),
                  child: SizedBox(
                    width: math.min(
                      _widest,
                      wide ? beside : constraints.maxWidth,
                    ),
                    child: ValueListenableBuilder<BossStatus?>(
                      valueListenable: status,
                      builder: (context, status, child) {
                        if (status == null) return const SizedBox.shrink();
                        return _BossPanel(status: status);
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BossPanel extends StatelessWidget {
  const _BossPanel({required this.status});

  final BossStatus status;

  static const _ember = Color(0xFFFF8A65);
  static const _calm = Color(0xFFC62828);
  static const _enraged = Color(0xFFFF5722);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _ember.withValues(alpha: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  status.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ember,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 1,
                  ),
                ),
              ),
              if (status.enraged)
                const Text(
                  'ENRAGED',
                  style: TextStyle(
                    color: _enraged,
                    fontWeight: FontWeight.bold,
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          // No numbers: the hero's panel is the one that counts life out.
          SizedBox(
            height: 8,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: status.fraction,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation<Color>(
                  status.enraged ? _enraged : _calm,
                ),
                semanticsLabel: '${status.name} health',
                semanticsValue: '${(status.fraction * 100).round()}%',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
