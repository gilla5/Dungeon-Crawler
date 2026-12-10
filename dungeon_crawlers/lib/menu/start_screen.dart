import 'dart:ui';

import 'package:flutter/material.dart';

import '../ui/game_colors.dart';
import 'continue_button.dart';
import '../save/game_saves.dart';
import '../save/run_checkpoint.dart';
import '../game/dungeon_levels.dart';
import '../game/game_page.dart';
import 'character_gallery_screen.dart';
import 'map_selection_screen.dart';
import '../settings/settings_dialog.dart';

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _backgroundController;

  /// The run CONTINUE would go back to, or null while there is none to
  /// offer: before the save has been read, or when it holds no run.
  RunCheckpoint? _savedRun;

  @override
  void initState() {
    super.initState();
    _backgroundController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    )..repeat(reverse: true);
    _loadSavedRun();
  }

  /// Reads the saved run, and shows or hides CONTINUE to match. The menu
  /// does not wait for it: PLAY is there from the first frame.
  Future<void> _loadSavedRun() async {
    final run = await gameSaves.loadRun(dungeonCount: dungeonLevels.length);
    if (!mounted) return;
    setState(() => _savedRun = run);
  }

  /// Opens [page] over the menu. Whatever is played there may have saved a
  /// run or finished one by the time the player is back here.
  Future<void> _open(Widget page) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
    await _loadSavedRun();
  }

  void _continueRun(RunCheckpoint run) {
    _open(
      GamePage(
        character: run.character,
        levelIndex: run.levelIndex,
        startingInventory: run.inventory,
        startingProgress: run.progress,
      ),
    );
  }

  @override
  void dispose() {
    _backgroundController.dispose();
    super.dispose();
  }

  void _openSettings() {
    showDialog<void>(
      context: context,
      builder: (context) => const SettingsDialog(),
    );
  }

  /// The least height the menu needs with the title above the buttons.
  static const double _tallMenuHeight = 430;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _backgroundController,
            builder: (context, child) {
              final offset = (_backgroundController.value - 0.5) * 28;
              return Transform.translate(
                offset: Offset(offset, offset * 0.35),
                child: Transform.scale(scale: 1.08, child: child),
              );
            },
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
              child: Image.asset(
                'assets/images/menu/dungeon.jpg',
                fit: BoxFit.cover,
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.28),
                  Colors.black.withValues(alpha: 0.62),
                  Colors.black.withValues(alpha: 0.9),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final savedRun = _savedRun;
                  final title = FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Text(
                          'DUNGEON',
                          style: TextStyle(
                            color: GameColors.gold,
                            fontSize: 48,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 8,
                            shadows: [
                              Shadow(blurRadius: 16, color: Colors.black),
                            ],
                          ),
                        ),
                        Text(
                          'CRAWLERS',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w300,
                            letterSpacing: 12,
                          ),
                        ),
                      ],
                    ),
                  );
                  final buttons = Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // CONTINUE's place is kept whether or not it is
                      // there. The save is read after the menu is up, and
                      // PLAY must not move from under a finger when the
                      // answer comes.
                      SizedBox(
                        width: ContinueButton.width,
                        height: ContinueButton.height + 14,
                        child: savedRun == null
                            ? null
                            : Align(
                                alignment: Alignment.topCenter,
                                child: ContinueButton(
                                  summary: runSummary(savedRun),
                                  onPressed: () => _continueRun(savedRun),
                                ),
                              ),
                      ),
                      _MenuButton(
                        label: 'PLAY',
                        icon: Icons.play_arrow_rounded,
                        onPressed: () => _open(const MapSelectionScreen()),
                      ),
                      const SizedBox(height: 14),
                      _MenuButton(
                        label: 'SETTINGS',
                        icon: Icons.settings_outlined,
                        onPressed: _openSettings,
                        subdued: true,
                      ),
                      const SizedBox(height: 14),
                      _MenuButton(
                        label: 'CHARACTERS',
                        icon: Icons.groups_2_outlined,
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const CharacterGalleryScreen(),
                          ),
                        ),
                        subdued: true,
                      ),
                    ],
                  );
                  const footer = Text(
                    'ENTER THE DARK. FIND YOUR WAY OUT.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      letterSpacing: 2,
                    ),
                  );

                  // A phone on its side is not tall enough for the title
                  // above four buttons, so there the title stands beside
                  // them. Either way the menu is made smaller before it is
                  // allowed to run off the screen.
                  final onItsSide =
                      constraints.maxHeight < _tallMenuHeight &&
                      constraints.maxWidth > constraints.maxHeight;
                  if (onItsSide) {
                    return Column(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Expanded(child: Center(child: title)),
                              const SizedBox(width: 20),
                              Expanded(
                                child: Center(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: buttons,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        footer,
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Expanded(
                        child: Align(
                          // A little above the middle, as it always was.
                          alignment: const Alignment(0, -0.2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: constraints.maxWidth,
                                  ),
                                  child: title,
                                ),
                                const SizedBox(height: 24),
                                buttons,
                              ],
                            ),
                          ),
                        ),
                      ),
                      footer,
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.subdued = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool subdued;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 270,
      height: 54,
      child: ElevatedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
        style: ElevatedButton.styleFrom(
          backgroundColor: subdued
              ? Colors.black.withValues(alpha: 0.52)
              : GameColors.ember,
          foregroundColor: Colors.white,
          side: BorderSide(
            color: subdued ? Colors.white38 : GameColors.gold,
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
