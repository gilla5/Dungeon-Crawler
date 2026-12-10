import 'package:flutter/material.dart';

import '../game/dungeon_levels.dart';
import '../ui/game_colors.dart';
import 'character_selection_screen.dart';

class MapSelectionScreen extends StatelessWidget {
  const MapSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('CHOOSE YOUR DUNGEON'),
        backgroundColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/menu/dungeon.jpg', fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.72)),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 90, 24, 24),
              children: [
                const Text(
                  'SELECT A DUNGEON',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: GameColors.gold,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 24),
                for (final (index, level) in dungeonLevels.indexed) ...[
                  if (index > 0) const SizedBox(height: 18),
                  _MapCard(
                    level: level,
                    onPressed: () => _startGame(context, index),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _startGame(BuildContext context, int levelIndex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CharacterSelectionScreen(levelIndex: levelIndex),
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.level, required this.onPressed});

  final DungeonLevel level;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.black.withValues(alpha: 0.65),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: level.color,
                child: Icon(level.icon, size: 30, color: Colors.white),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      level.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      level.subtitle,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
  }
}
