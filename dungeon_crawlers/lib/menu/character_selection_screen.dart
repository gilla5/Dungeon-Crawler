import 'package:flutter/material.dart';

import '../player/playable_character.dart';
import '../save/game_saves.dart';
import '../game/dungeon_levels.dart';
import '../game/game_page.dart';
import 'character_widgets.dart';

class CharacterSelectionScreen extends StatefulWidget {
  const CharacterSelectionScreen({required this.levelIndex, super.key});

  final int levelIndex;

  @override
  State<CharacterSelectionScreen> createState() =>
      _CharacterSelectionScreenState();
}

class _CharacterSelectionScreenState extends State<CharacterSelectionScreen> {
  int _selectedIndex = 0;

  /// Whether ENTER THE DUNGEON has been tapped and is being acted on, so
  /// that a second tap does not start a second game.
  bool _entering = false;

  /// The shortest side a screen can have and be a tablet's, by Android's
  /// own reckoning. A screen on its side and shorter than this is a
  /// phone's.
  static const double _tabletShortestSide = 600;

  /// Starts a new run with [character]. A new run's first save takes the
  /// place of the run already saved, if there is one, so the player is
  /// asked first: here, at the step that does it, and not at PLAY, which
  /// only leads to looking at dungeons and heroes.
  Future<void> _enterDungeon(PlayableCharacter character) async {
    if (_entering) return;
    _entering = true;
    try {
      final saved = await gameSaves.loadRun(dungeonCount: dungeonLevels.length);
      if (!mounted) return;
      if (saved != null) {
        final replace = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF1C1510),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: const BorderSide(color: Color(0xFFE7D2A4), width: 2),
            ),
            title: const Text(
              'Start a new run?',
              style: TextStyle(color: Color(0xFFE7D2A4)),
            ),
            content: Text(
              'The saved run will be replaced:\n${runSummary(saved)}',
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text(
                  'CANCEL',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF8F351F),
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('START NEW RUN'),
              ),
            ],
          ),
        );
        if (replace != true || !mounted) return;
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              GamePage(levelIndex: widget.levelIndex, character: character),
        ),
      );
    } finally {
      _entering = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = playableCharacters[_selectedIndex];
    final currentLevel = dungeonLevels[widget.levelIndex];

    // A phone on its side has no height for the roster above the chosen
    // hero above the button: laid out so, the roster is left no room at all
    // and the button runs off the bottom. There the roster stands beside
    // the other two. A tablet on its side has the height, and keeps the
    // upright layout.
    final screen = MediaQuery.sizeOf(context);
    final onItsSide =
        screen.width > screen.height && screen.height < _tabletShortestSide;

    // Dungeon Character Roster Grid
    final roster = GridView.builder(
      itemCount: playableCharacters.length,
      gridDelegate: onItsSide
          // As many to a row as fit at about the size they are on a phone
          // held upright, so that at least one row of heroes shows whole.
          ? const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 150,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.92,
            )
          : const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.92,
            ),
      itemBuilder: (context, index) {
        final character = playableCharacters[index];
        return _DungeonRosterTile(
          character: character,
          selected: index == _selectedIndex,
          onPressed: () => setState(() => _selectedIndex = index),
        );
      },
    );

    // Selected Hero Dungeon Showcase Card
    final showcase = _DungeonHeroShowcase(character: selected);

    // Enter Dungeon Action Button (FittedBox to prevent right overflow)
    final enterButton = SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF8F351F),
          foregroundColor: Colors.white,
          elevation: 8,
          shadowColor: Colors.black,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: const BorderSide(color: Color(0xFFE7D2A4), width: 2),
          ),
        ),
        onPressed: () => _enterDungeon(selected),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.local_fire_department_rounded,
                size: 26,
                color: Color(0xFFE7D2A4),
              ),
              const SizedBox(width: 8),
              Text(
                'ENTER THE DUNGEON (${selected.name.toUpperCase()})',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                  color: Colors.white,
                  shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'SELECT YOUR CRAWLER',
          style: TextStyle(
            color: Color(0xFFE7D2A4),
            fontWeight: FontWeight.bold,
            letterSpacing: 3,
          ),
        ),
        backgroundColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/menu/dungeon.jpg', fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.85)),
          SafeArea(
            child: Padding(
              // The safe area already ends under the title bar. On its
              // side the screen cannot spare the further gap.
              padding: EdgeInsets.fromLTRB(16, onItsSide ? 8 : 60, 16, 16),
              child: Column(
                children: [
                  // Dungeon Responsive Header
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF3D2C1E),
                          border: Border.all(
                            color: const Color(0xFFE7D2A4),
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black87,
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.groups_2_outlined,
                              size: 18,
                              color: Color(0xFFE7D2A4),
                            ),
                            SizedBox(width: 8),
                            Text(
                              'DUNGEON HEROES',
                              style: TextStyle(
                                color: Color(0xFFE7D2A4),
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.8),
                          border: Border.all(color: const Color(0xFF8F351F)),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'LOCATION: ${currentLevel.name.toUpperCase()}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  if (onItsSide)
                    // The roster on the left, and on the right the chosen
                    // hero above the button. The button is not in anything
                    // that scrolls, so all of it is always there to press.
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: roster),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              children: [
                                Expanded(
                                  child: SingleChildScrollView(child: showcase),
                                ),
                                const SizedBox(height: 12),
                                enterButton,
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    Expanded(child: roster),
                    const SizedBox(height: 12),
                    showcase,
                    const SizedBox(height: 12),
                    enterButton,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DungeonRosterTile extends StatelessWidget {
  const _DungeonRosterTile({
    required this.character,
    required this.selected,
    required this.onPressed,
  });

  final PlayableCharacter character;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? const Color(0xFFE7D2A4) : const Color(0xFF3D2C1E),
          width: selected ? 3.0 : 1.5,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: character.accentColor.withValues(alpha: 0.5),
                  blurRadius: 14,
                  spreadRadius: 2,
                ),
              ]
            : [],
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? [
                  character.accentColor.withValues(alpha: 0.4),
                  const Color(0xFF181310),
                ]
              : [
                  const Color(0xFF2A2017),
                  Colors.black.withValues(alpha: 0.9),
                ],
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          child: Stack(
            children: [
              // Single Large Character PNG Portrait
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: CharacterPortrait(
                    character: character,
                    size: 160,
                  ),
                ),
              ),

              // Selected Hero Badge
              if (selected)
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3D2C1E),
                      border: Border.all(color: const Color(0xFFE7D2A4)),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: const Text(
                      'ACTIVE',
                      style: TextStyle(
                        color: Color(0xFFE7D2A4),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),

              // Dungeon Stone Nameplate
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF3D2C1E)
                        : Colors.black.withValues(alpha: 0.85),
                    border: Border(
                      top: BorderSide(
                        color: selected
                            ? const Color(0xFFE7D2A4)
                            : Colors.white12,
                        width: 1,
                      ),
                    ),
                  ),
                  child: Text(
                    character.name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected
                          ? const Color(0xFFE7D2A4)
                          : Colors.white70,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DungeonHeroShowcase extends StatelessWidget {
  const _DungeonHeroShowcase({required this.character});

  final PlayableCharacter character;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1510),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE7D2A4), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black87,
            blurRadius: 10,
          ),
        ],
      ),
      child: Row(
        children: [
          CharacterPortrait(
            character: character,
            size: 68,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  character.name.toUpperCase(),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFE7D2A4),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  character.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                StatBar(
                  label: 'ATK',
                  value: character.attackStat,
                  color: const Color(0xFFD32F2F),
                ),
                const SizedBox(height: 3),
                StatBar(
                  label: 'SPD',
                  value: character.speedStat,
                  color: const Color(0xFF0288D1),
                ),
                const SizedBox(height: 3),
                StatBar(
                  label: 'DEF',
                  value: character.defenseStat,
                  color: const Color(0xFF388E3C),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
