import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../ui/game_colors.dart';

/// The on-screen attack and defend buttons, so the game can be played with no
/// keyboard. They sit at the bottom right, opposite the joystick Bonfire draws
/// at the bottom left, with the attack button level with the joystick.
///
/// They are Flutter widgets above the game, not part of Bonfire's joystick:
/// a finger on a button is a pointer of its own, so it works while another
/// finger holds the joystick, and the buttons can respect the safe area.
class TouchActionButtons extends StatelessWidget {
  const TouchActionButtons({
    required this.onAttack,
    required this.onDefend,
    super.key,
  });

  /// Called as a finger lands on the attack button.
  final VoidCallback onAttack;

  /// Called as a finger lands on the defend button.
  final VoidCallback onDefend;

  static const double attackSize = 72;
  static const double defendSize = 56;

  /// Space left free at the right edge of the screen.
  static const double rightMargin = 24;

  /// Space left free below the attack button. It clears the hints pill, even
  /// wrapped onto several lines, and puts the middle of the button 140 px up,
  /// which is where the middle of the joystick is.
  static const double bottomMargin = 104;

  /// How far the middle of the defend button is to the left of and above the
  /// middle of the attack button. Mostly above, so that on a screen 360 wide
  /// the buttons stay clear of the area in which the joystick takes touches,
  /// which ends 230 px from the left.
  static const double _defendLeft = 32;
  static const double _defendUp = 68;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.only(
            right: rightMargin,
            bottom: bottomMargin,
          ),
          child: SizedBox(
            width: (attackSize + defendSize) / 2 + _defendLeft,
            height: (attackSize + defendSize) / 2 + _defendUp,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  child: _ActionButton(
                    label: 'Defend',
                    size: defendSize,
                    color: Colors.black.withValues(alpha: 0.6),
                    onPressed: onDefend,
                    child: const Icon(Icons.shield_rounded, size: 28),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: _ActionButton(
                    label: 'Attack',
                    size: attackSize,
                    color: GameColors.ember.withValues(alpha: 0.8),
                    onPressed: onAttack,
                    child: const _SwordIcon(size: 40),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button for an action in the game. It reports the touch as the
/// finger lands, not as it lifts: a tap handler would make every blow late by
/// the length of the press.
class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.label,
    required this.size,
    required this.color,
    required this.onPressed,
    required this.child,
  });

  /// What a screen reader calls the button. It shows no text.
  final String label;
  final double size;
  final Color color;
  final VoidCallback onPressed;
  final Widget child;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    // A finger can lift after the button has gone: the player left the game,
    // or hid the on-screen controls, with a thumb still down. Flutter sends
    // the lift to the button that was touched all the same.
    if (!mounted || _pressed == pressed) return;
    setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      // A screen reader activates the button without a pointer.
      onTap: widget.onPressed,
      // A raw Listener, not a gesture detector: it takes part in no gesture
      // arena, so nothing can delay it or take the touch away from it.
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          _setPressed(true);
          widget.onPressed();
        },
        onPointerUp: (_) => _setPressed(false),
        onPointerCancel: (_) => _setPressed(false),
        child: Container(
          width: widget.size,
          height: widget.size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _pressed
                ? GameColors.gold.withValues(alpha: 0.9)
                : widget.color,
            border: Border.all(
              color: GameColors.gold.withValues(alpha: 0.8),
              width: 2,
            ),
          ),
          child: IconTheme.merge(
            data: IconThemeData(
              color: _pressed ? GameColors.panel : GameColors.gold,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// A sword, drawn here because Material has no sword icon. It takes its colour
/// from the icon theme, as an [Icon] does.
class _SwordIcon extends StatelessWidget {
  const _SwordIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SwordPainter(IconTheme.of(context).color ?? Colors.white),
    );
  }
}

class _SwordPainter extends CustomPainter {
  const _SwordPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    // Drawn point up around the middle of the icon, in fractions of its side,
    // then turned to point up and to the right, where its diagonal has room.
    final unit = size.shortestSide;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(math.pi / 4);
    canvas.scale(unit);

    final blade = Path()
      ..moveTo(0, -0.62)
      ..lineTo(0.09, -0.48)
      ..lineTo(0.09, 0.14)
      ..lineTo(-0.09, 0.14)
      ..lineTo(-0.09, -0.48)
      ..close();
    canvas.drawPath(blade, paint);

    final guard = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(0, 0.19), width: 0.5, height: 0.1),
      const Radius.circular(0.05),
    );
    canvas.drawRRect(guard, paint);

    final grip = Rect.fromCenter(
      center: const Offset(0, 0.35),
      width: 0.1,
      height: 0.24,
    );
    canvas.drawRect(grip, paint);
    canvas.drawCircle(const Offset(0, 0.52), 0.08, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(_SwordPainter oldDelegate) => oldDelegate.color != color;
}
