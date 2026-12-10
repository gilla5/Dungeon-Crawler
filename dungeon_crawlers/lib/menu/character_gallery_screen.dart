import 'package:flutter/material.dart';

import '../player/playable_character.dart';
import '../ui/game_colors.dart';
import 'character_widgets.dart';

class CharacterGalleryScreen extends StatelessWidget {
  const CharacterGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CHARACTER GALLERY'),
        backgroundColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/menu/dungeon.jpg', fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.78)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 82, 18, 24),
              children: [
                const Text(
                  'MEET THE CRAWLERS',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: GameColors.gold,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Explore stats and combat styles for each fighter.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 20),
                ...playableCharacters.map(
                  (character) => Card(
                    color: Colors.black.withValues(alpha: 0.68),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: character.accentColor.withValues(alpha: 0.6),
                      ),
                    ),
                    margin: const EdgeInsets.only(bottom: 14),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CharacterPortrait(
                            character: character,
                            size: 80,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  character.name.toUpperCase(),
                                  style: TextStyle(
                                    color: character.accentColor,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  character.description,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                StatBar(
                                  label: 'ATK',
                                  value: character.attackStat,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(height: 3),
                                StatBar(
                                  label: 'SPD',
                                  value: character.speedStat,
                                  color: Colors.lightBlueAccent,
                                ),
                                const SizedBox(height: 3),
                                StatBar(
                                  label: 'DEF',
                                  value: character.defenseStat,
                                  color: Colors.lightGreenAccent,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
