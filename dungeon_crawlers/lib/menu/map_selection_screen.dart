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
                _MapCard(
                  title: dungeonLevels[0].name,
                  subtitle: 'A silent vault of forgotten secrets',
                  color: const Color(0xFF167D7A),
                  icon: Icons.nightlight_round,
                  onPressed: () => _startGame(context, 0),
                ),
                const SizedBox(height: 18),
                _MapCard(
                  title: dungeonLevels[1].name,
                  subtitle: 'Lava, ash, and a dangerous descent',
                  color: const Color(0xFF9B401F),
                  icon: Icons.local_fire_department_rounded,
                  onPressed: () => _startGame(context, 1),
                ),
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
  const _MapCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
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
                backgroundColor: color,
                child: Icon(icon, size: 30, color: Colors.white),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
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
