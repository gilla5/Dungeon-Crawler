import 'package:flutter/material.dart';

import '../player/playable_character.dart';

/// One of a hero's stats as five segments, [value] of them lit in [color],
/// on the character selection and gallery screens.
class StatBar extends StatelessWidget {
  const StatBar({
    required this.label,
    required this.value,
    required this.color,
    super.key,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(width: 6),
        Row(
          children: List.generate(
            5,
            (i) => Container(
              margin: const EdgeInsets.only(left: 2),
              width: 10,
              height: 7,
              decoration: BoxDecoration(
                color: i < value ? color : Colors.white12,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A hero's first idle frame, [size] square, cut from their sprite sheet.
class CharacterPortrait extends StatelessWidget {
  const CharacterPortrait({
    required this.character,
    required this.size,
    super.key,
  });

  final PlayableCharacter character;
  final double size;

  @override
  Widget build(BuildContext context) {
    final frameCount = character.idleFrames;
    final texW = character.textureWidth.toDouble();
    final texH = character.textureHeight.toDouble();
    final totalW = texW * frameCount;

    return SizedBox(
      width: size,
      height: size,
      child: FittedBox(
        fit: BoxFit.contain,
        child: ClipRect(
          child: Align(
            alignment: Alignment.topLeft,
            widthFactor: 1 / frameCount,
            heightFactor: 1.0,
            child: Image.asset(
              'assets/images/${character.idleAsset}',
              width: totalW,
              height: texH,
              filterQuality: FilterQuality.none,
            ),
          ),
        ),
      ),
    );
  }
}
