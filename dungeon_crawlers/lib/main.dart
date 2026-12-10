import 'dart:async' as async;
import 'dart:ui';

import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';

import 'audio/audioplayers_game_audio.dart';
import 'audio/game_audio.dart';
import 'audio/sound_lifecycle.dart';
import 'enemies/boss_status.dart';
import 'enemies/boss_type.dart';
import 'enemies/dungeon_boss.dart';
import 'enemies/dungeon_enemy.dart';
import 'enemies/enemy_spawns.dart';
import 'enemies/enemy_type.dart';
import 'hud/attack_label.dart';
import 'hud/boss_health_bar.dart';
import 'hud/controls_hint.dart';
import 'hud/fps_counter.dart';
import 'hud/life_text.dart';
import 'hud/pause_menu.dart';
import 'hud/touch_action_buttons.dart';
import 'hud/xp_bar.dart';
import 'inventory/inventory.dart';
import 'inventory/inventory_panel.dart';
import 'maps/molten_depths_map.dart';
import 'maps/night_vault_map.dart';
import 'menu/continue_button.dart';
import 'player/hero_player.dart';
import 'player/playable_character.dart';
import 'progression/hero_progress.dart';
import 'save/game_saves.dart';
import 'save/prefs_save_store.dart';
import 'save/run_checkpoint.dart';
import 'settings/game_settings.dart';

/// Makes what `main` plays the game's sound through: the device's audio.
/// It is a variable so that the tests that run `main` can put a fake in its
/// place first. The real one cannot be made where there is no audio plugin
/// to talk to, and fails the test that tries.
GameAudio Function() createDeviceAudio = AudioplayersGameAudio.new;

/// Gives the game the device's audio. Here and nowhere else, as with the
/// saves: no test that only shows the widgets makes a sound.
///
/// Nothing waits for the device to be ready, which takes loading every
/// sound: the menus are silent anyway, and a sound asked for before then is
/// only not heard.
void _startAudio() {
  try {
    final device = createDeviceAudio();
    gameSounds = GameSounds(
      device,
      settings: GameSettingsController.instance.value,
    );
    device.init().catchError((Object _) {
      // Silence, then.
    });
  } catch (_) {
    // No sound. The game is the same without it.
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Here and nowhere else: tests show the widgets without running this, so
  // none of them reaches the device's storage.
  gameSaves = GameSaves(PrefsSaveStore());
  // Before the settings are read: they reach the sound as they arrive, now
  // or late, like every later change to them.
  _startAudio();
  try {
    // Before the first frame, so that it is drawn with the player's own
    // settings. This gives up after [GameSaves.readTimeout]: a slow or
    // broken store costs the settings, never the game.
    await GameSettingsController.instance.load();
  } catch (_) {
    // The defaults will do.
  }
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dungeon Crawlers',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF3D2C1E),
          brightness: Brightness.dark,
        ),
      ),
      // Round every page: no sound while the app is in the background.
      builder: (context, child) => SoundLifecycle(child: child!),
      home: const StartScreen(),
    );
  }
}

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
    final run = await gameSaves.loadRun(dungeonCount: _levels.length);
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
                            color: Color(0xFFE7D2A4),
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
                                  summary: _runSummary(savedRun),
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
                    color: Color(0xFFE7D2A4),
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 24),
                _MapCard(
                  title: _levels[0].name,
                  subtitle: 'A silent vault of forgotten secrets',
                  color: const Color(0xFF167D7A),
                  icon: Icons.nightlight_round,
                  onPressed: () => _startGame(context, 0),
                ),
                const SizedBox(height: 18),
                _MapCard(
                  title: _levels[1].name,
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
      final saved = await gameSaves.loadRun(dungeonCount: _levels.length);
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
              'The saved run will be replaced:\n${_runSummary(saved)}',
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
    final currentLevel = _levels[widget.levelIndex];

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
                  child: _CharacterPortrait(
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
          _CharacterPortrait(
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
                _StatBar(
                  label: 'ATK',
                  value: character.attackStat,
                  color: const Color(0xFFD32F2F),
                ),
                const SizedBox(height: 3),
                _StatBar(
                  label: 'SPD',
                  value: character.speedStat,
                  color: const Color(0xFF0288D1),
                ),
                const SizedBox(height: 3),
                _StatBar(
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

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.value,
    required this.color,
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
                    color: Color(0xFFE7D2A4),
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
                          _CharacterPortrait(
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
                                _StatBar(
                                  label: 'ATK',
                                  value: character.attackStat,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(height: 3),
                                _StatBar(
                                  label: 'SPD',
                                  value: character.speedStat,
                                  color: Colors.lightBlueAccent,
                                ),
                                const SizedBox(height: 3),
                                _StatBar(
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

class _CharacterPortrait extends StatelessWidget {
  const _CharacterPortrait({
    required this.character,
    required this.size,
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

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late GameSettings _workingSettings;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _workingSettings = GameSettingsController.instance.value;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _applyAndSave() {
    GameSettingsController.instance.update(_workingSettings);
    Navigator.of(context).pop();
  }

  /// Puts the defaults in the working copy. Like every other control here,
  /// it takes effect only on SAVE & CLOSE.
  void _resetDefaults() {
    setState(() {
      _workingSettings = const GameSettings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final dialogWidth = (media.width * 0.92).clamp(280.0, 520.0);
    final dialogHeight = (media.height * 0.88).clamp(340.0, 580.0);

    return Dialog(
      backgroundColor: const Color(0xFF1C1510),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFE7D2A4), width: 1.5),
      ),
      child: Container(
        width: dialogWidth,
        height: dialogHeight,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                const Icon(
                  Icons.settings_suggest_rounded,
                  color: Color(0xFFE7D2A4),
                  size: 24,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'GAME SETTINGS',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFFE7D2A4),
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Tab Navigation (Scrollable on small screens)
            TabBar(
              controller: _tabController,
              indicatorColor: const Color(0xFFE7D2A4),
              labelColor: const Color(0xFFE7D2A4),
              unselectedLabelColor: Colors.white54,
              isScrollable: media.width < 450,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
              tabs: const [
                Tab(icon: Icon(Icons.tune_rounded, size: 18), text: 'CONTROLS'),
                Tab(icon: Icon(Icons.wb_sunny_outlined, size: 18), text: 'DISPLAY'),
                Tab(icon: Icon(Icons.volume_up_outlined, size: 18), text: 'AUDIO'),
                Tab(icon: Icon(Icons.sports_esports_outlined, size: 18), text: 'GAMEPLAY'),
              ],
            ),
            const SizedBox(height: 12),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildControlsTab(),
                  _buildDisplayTab(),
                  _buildAudioTab(),
                  _buildGameplayTab(),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Footer Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _resetDefaults,
                  icon: const Icon(Icons.restart_alt_rounded, color: Colors.white54, size: 18),
                  label: const Text(
                    'RESET',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8F351F),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: const BorderSide(color: Color(0xFFE7D2A4)),
                    ),
                  ),
                  onPressed: _applyAndSave,
                  child: const Text('SAVE & CLOSE', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsTab() {
    return ListView(
      children: [
        _buildSliderTile(
          title: 'JOYSTICK SENSITIVITY',
          subtitle: 'Adjust movement speed and responsiveness multiplier',
          icon: Icons.speed_rounded,
          value: _workingSettings.joystickSensitivity,
          min: 0.5,
          max: 2.0,
          divisions: 15,
          valueLabel: '${_workingSettings.joystickSensitivity.toStringAsFixed(1)}x',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(joystickSensitivity: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.touch_app_outlined, color: Color(0xFFE7D2A4)),
          title: const Text(
            'ON-SCREEN CONTROLS',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          subtitle: const Text(
            'Show the joystick and the attack and defend buttons',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          activeThumbColor: const Color(0xFFE7D2A4),
          value: _workingSettings.showVirtualJoystick,
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(showVirtualJoystick: val);
            });
          },
        ),
      ],
    );
  }

  Widget _buildDisplayTab() {
    return ListView(
      children: [
        _buildSliderTile(
          title: 'DUNGEON BRIGHTNESS',
          subtitle: 'Adjust ambient lighting level in dark dungeon corridors',
          icon: Icons.wb_sunny_rounded,
          value: _workingSettings.brightness,
          min: 0.1,
          max: 1.0,
          divisions: 18,
          valueLabel: '${(_workingSettings.brightness * 100).round()}%',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(brightness: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        _buildSliderTile(
          title: 'CAMERA ZOOM',
          subtitle: 'Adjust field of view distance to hero character',
          icon: Icons.zoom_in_rounded,
          value: _workingSettings.cameraZoom,
          min: 0.8,
          max: 1.5,
          divisions: 7,
          valueLabel: '${_workingSettings.cameraZoom.toStringAsFixed(1)}x',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(cameraZoom: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        const Text(
          'VISUAL STYLE PRESET',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: ['Normal', 'Moody Dark', 'Sepia Vintage', 'High Contrast'].map((preset) {
            final isSelected = _workingSettings.visualPreset == preset;
            return ChoiceChip(
              label: Text(preset),
              selected: isSelected,
              selectedColor: const Color(0xFF8F351F),
              backgroundColor: const Color(0xFF2A2017),
              labelStyle: TextStyle(
                color: isSelected ? const Color(0xFFE7D2A4) : Colors.white70,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 11,
              ),
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _workingSettings = _workingSettings.copyWith(visualPreset: preset);
                  });
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  /// Lets the player hear the volume the sliders are at now, before it is
  /// saved: one blow, as loud as blows would be. Called as a volume slider
  /// is let go, and not while it moves, which would be a blow a notch.
  void _previewVolume(double _) {
    gameSounds.preview(Sfx.hit, _workingSettings);
  }

  Widget _buildAudioTab() {
    return ListView(
      children: [
        _buildSliderTile(
          title: 'MASTER VOLUME',
          subtitle: 'Everything: the dungeon ambience and every sound effect',
          icon: Icons.volume_up_rounded,
          value: _workingSettings.masterVolume,
          min: 0.0,
          max: 1.0,
          divisions: 20,
          valueLabel: '${(_workingSettings.masterVolume * 100).round()}%',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(masterVolume: val);
            });
          },
          onChangeEnd: _previewVolume,
        ),
        const Divider(color: Colors.white12, height: 20),
        _buildSliderTile(
          title: 'SOUND EFFECTS (SFX)',
          subtitle: 'Combat, pickup, level-up, victory and defeat sounds',
          icon: Icons.graphic_eq_rounded,
          value: _workingSettings.sfxVolume,
          min: 0.0,
          max: 1.0,
          divisions: 20,
          valueLabel: '${(_workingSettings.sfxVolume * 100).round()}%',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(sfxVolume: val);
            });
          },
          onChangeEnd: _previewVolume,
        ),
        const SizedBox(height: 4),
        // What the sliders do not say for themselves. Like every setting
        // here these take effect on SAVE & CLOSE, so the ambience that may
        // be playing behind the dialog does not move with the slider.
        const Text(
          'Let go of a slider to hear a blow at that volume. '
          'At 0% nothing is played.',
          style: TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildGameplayTab() {
    return ListView(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFE7D2A4)),
          title: const Text(
            'SHOW HINTS & TIPS',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          subtitle: const Text(
            'Display helpful controls and dungeon survival tips during gameplay',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          activeThumbColor: const Color(0xFFE7D2A4),
          value: _workingSettings.showHints,
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(showHints: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.monitor_heart_outlined, color: Color(0xFFE7D2A4)),
          title: const Text(
            'PERFORMANCE & FPS COUNTER',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          subtitle: const Text(
            'Display real-time frame rate (FPS) overlay in game window',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          activeThumbColor: const Color(0xFFE7D2A4),
          value: _workingSettings.showFps,
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(showFps: val);
            });
          },
        ),
      ],
    );
  }

  Widget _buildSliderTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String valueLabel,
    required ValueChanged<double> onChanged,
    ValueChanged<double>? onChangeEnd,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFFE7D2A4), size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF3D2C1E),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFE7D2A4)),
              ),
              child: Text(
                valueLabel,
                style: const TextStyle(
                  color: Color(0xFFE7D2A4),
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: const Color(0xFF8F351F),
            inactiveTrackColor: Colors.white12,
            thumbColor: const Color(0xFFE7D2A4),
            overlayColor: const Color(0xFFE7D2A4).withValues(alpha: 0.2),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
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
              : const Color(0xFF8F351F),
          foregroundColor: Colors.white,
          side: BorderSide(
            color: subdued ? Colors.white38 : const Color(0xFFE7D2A4),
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

/// What CONTINUE and the warning before a new run say of a saved run: who,
/// where, and how far along.
String _runSummary(RunCheckpoint run) {
  return '${run.character.name} \u00b7 ${_levels[run.levelIndex].name} '
      '\u00b7 LV ${run.progress.level}';
}

/// The playable levels, in order. Each entry pairs a display name with the
/// function that builds that level's [WorldMap], player spawn position, tile size,
/// the enemies that stand in it when it starts, and the boss that holds its
/// exit shut, if it has one.
final _levels =
    <
      ({
        String name,
        WorldMap Function({
          required VoidCallback onExit,
          required void Function(GameItem item) onPickup,
          bool Function()? isExitLocked,
          VoidCallback? onExitLocked,
        })
        build,
        Vector2 spawnPosition,
        double mapTileSize,
        List<EnemySpawn> enemies,
        BossType? boss,
      })
    >[
      (
        name: 'The Night Vault',
        build: buildNightVaultMap,
        spawnPosition: Vector2(
          24 * 25,
          24 * 56,
        ), // Starting point in top-left room near upper bookcases
        mapTileSize: 24,
        enemies: nightVaultEnemySpawns,
        boss: null,
      ),
      (
        name: 'The Molten Depths',
        build: buildMoltenDepthsMap,
        spawnPosition: Vector2(
          24 * 46,
          24 * 72,
        ), // Cooled Landing, the safe room at the south end
        mapTileSize: 24,
        enemies: moltenDepthsEnemySpawns,
        boss: forgeWarden,
      ),
    ];

class GamePage extends StatefulWidget {
  const GamePage({
    required this.character,
    super.key,
    this.levelIndex = 0,
    this.startingProgress = const ProgressSnapshot(),
    this.startingInventory = const InventorySnapshot.empty(),
  });

  final int levelIndex;
  final PlayableCharacter character;

  /// The level and experience the hero starts the run with: level 1 with
  /// none, for a new run.
  final ProgressSnapshot startingProgress;

  /// What the hero carries as the run starts: nothing, for a new run. A
  /// run that is continued starts with what its save holds.
  final InventorySnapshot startingInventory;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> with WidgetsBindingObserver {
  late int _levelIndex = widget.levelIndex;
  late double _currentLife = _progress.maxLife;
  late double _maxLife = _progress.maxLife;
  bool _isDead = false;
  bool _hasWon = false;
  int _gameKeyCounter = 0;

  /// What the player carries this run. It survives level changes; TRY AGAIN
  /// puts it back to [_levelStartInventory], because pickups respawn.
  final Inventory _inventory = Inventory();

  /// The inventory as the current level began. Taken in [initState] and at
  /// each level exit. It must not be taken lazily: the first read is the
  /// first TRY AGAIN, by which time the level's pickups are already in it.
  late InventorySnapshot _levelStartInventory;

  /// The hero's level and experience this run. Like the inventory, it
  /// survives level changes, and TRY AGAIN puts it back to
  /// [_levelStartProgress]: the enemies are back too, and what they were
  /// worth would otherwise be had again with every death.
  late final HeroProgress _progress = HeroProgress.fromSnapshot(
    widget.startingProgress,
  );

  /// The progress as the current level began, taken when
  /// [_levelStartInventory] is.
  late ProgressSnapshot _levelStartProgress;
  BonfireGameInterface? _game;

  /// The game of the level attempt being played: its map, hero and enemies.
  /// Built once, by [_buildGame], and shown again unchanged every time the
  /// page rebuilds, which it does whenever the health bar moves. Bonfire
  /// only ever uses the first widget it is given, so building a new one each
  /// time made a map, a hero and every enemy just to throw them away.
  /// Cleared when the level changes or is retried, so that the next build
  /// starts a new game with everything back in place.
  Widget? _gameWidget;
  String? _pickupMessage;
  async.Timer? _pickupMessageTimer;

  /// A line waiting for the one on screen to have had its two seconds: the
  /// level the boss's death was worth, behind the news that the exit is
  /// open. It is kept here and not in the timer so that a message shown
  /// meanwhile puts it off and does not lose it. The boss always leaves a
  /// potion where the hero is standing, and 'Picked up Health Potion' would
  /// otherwise be the last the player heard of the largest award there is.
  String? _queuedMessage;

  /// How the fight with the level's boss stands, for the bar on the HUD:
  /// null until the boss notices the hero, and again once it is dead. It
  /// is a notifier of its own so that a blow on the boss redraws the bar
  /// and not the page.
  final ValueNotifier<BossStatus?> _bossStatus = ValueNotifier(null);

  /// Whether this level attempt's boss is dead. The exit of a level with a
  /// boss stays locked until it is.
  bool _bossDefeated = false;

  HeroPlayer? get _hero {
    final player = _game?.player;
    return player is HeroPlayer ? player : null;
  }

  /// The hero an on-screen button may command right now: none while the
  /// level is loading or once the run is over. Nor while the game is paused,
  /// because pausing the engine does not stop a touch from reaching a button.
  HeroPlayer? get _heroTakingOrders {
    final game = _game;
    if (game == null || game.paused || _isDead || _hasWon) return null;
    return _hero;
  }

  @override
  void initState() {
    super.initState();
    _inventory.restore(widget.startingInventory);
    _levelStartInventory = _inventory.snapshot();
    _levelStartProgress = _progress.snapshot();
    _inventory.addListener(_onInventoryChanged);
    _progress.addListener(_saveRunAsItStands);
    GameSettingsController.instance.addListener(_applyLiveSettings);
    WidgetsBinding.instance.addObserver(this);
    // The dungeon's ambience plays for as long as a dungeon is being
    // played: through level changes, until the run ends or the page goes.
    gameSounds.startAmbience(this);
    // A new run takes the place of the run that was saved now, as its first
    // dungeon begins, and not when the player went to choose one.
    _saveRun();
  }

  /// The app has gone to the background with a game in play: a call, the
  /// home button, the screen turned off. The game pauses, and the player
  /// comes back to the pause menu and not to a fight already under way.
  ///
  /// Bonfire stops the game itself while the app is away, but starts it
  /// again the moment the app is back, unless it finds it paused by
  /// someone else, as it is here.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _openPauseMenu();
    }
  }

  /// Saves the run as the level about to be played begins: the very state
  /// TRY AGAIN goes back to. Called as each level starts, and again when
  /// the hero dies, so that CONTINUE after a death gives what TRY AGAIN
  /// gives. Nothing waits for it.
  void _saveRun() {
    gameSaves.saveRun(
      RunCheckpoint(
        character: widget.character,
        levelIndex: _levelIndex,
        inventory: _levelStartInventory,
        progress: _levelStartProgress,
      ),
    );
  }

  /// Saves the run as it stands now: this dungeon, to be started again from
  /// its entrance, with everything the hero carries, has equipped and has
  /// become in it so far. Called whenever the inventory or the progress
  /// changes, so that closing the app at any moment loses none of it.
  ///
  /// Not once the hero has fallen or the run is won: a death puts the save
  /// back to the dungeon's start ([_handleDeath]), and a win removes it.
  /// What CONTINUE does not bring back is the dungeon itself: its enemies
  /// and the items lying in it are all there again.
  void _saveRunAsItStands() {
    if (!mounted || _isDead || _hasWon || (_hero?.isDead ?? false)) return;
    gameSaves.saveRun(
      RunCheckpoint(
        character: widget.character,
        levelIndex: _levelIndex,
        inventory: _inventory.snapshot(),
        progress: _progress.snapshot(),
      ),
    );
  }

  @override
  void dispose() {
    GameSettingsController.instance.removeListener(_applyLiveSettings);
    WidgetsBinding.instance.removeObserver(this);
    gameSounds.stopAmbience(this);
    _pickupMessageTimer?.cancel();
    _inventory.dispose();
    _progress.dispose();
    _bossStatus.dispose();
    super.dispose();
  }

  /// Applies the settings a running game can take on without being rebuilt.
  /// Bonfire reads its widget's arguments only once, when the game is created,
  /// so later changes have to be pushed into the game here.
  void _applyLiveSettings() {
    final game = _game;
    if (game == null || !mounted) return;
    final settings = GameSettingsController.instance.value;
    _showJoystick(game, show: settings.showVirtualJoystick);

    _applyCameraZoom(game, settings);
  }

  void _applyCameraZoom(BonfireGameInterface game, GameSettings settings) {
    final zoom = _cameraZoomFor(settings);
    if ((game.camera.zoom - zoom).abs() > 0.0001) {
      game.camera.zoom = zoom;
      // How far the camera may travel depends on how much of the map it shows.
      game.camera.updateBoundsAndZoomFit();
    }
  }

  /// The zoom is worked out from the size of the screen, and Bonfire takes
  /// it only when the game is made. A window resized or a phone turned
  /// changes the screen, and reaches the page here: the camera is set again
  /// so that it still shows 16 tiles across.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final game = _game;
    if (game == null) return;
    _applyCameraZoom(game, GameSettingsController.instance.value);
  }

  double _cameraZoomFor(GameSettings settings) {
    final tileSize = _levels[_levelIndex].mapTileSize;
    return getZoomFromMaxVisibleTile(context, tileSize, 16) *
        settings.cameraZoom;
  }

  void _showJoystick(BonfireGameInterface game, {required bool show}) {
    final joysticks = game.queryHud<Joystick>().where((j) => !j.isRemoving);
    if (!show) {
      for (final joystick in joysticks.toList()) {
        joystick.removeFromParent();
      }
    } else if (joysticks.isEmpty) {
      game.addHud(
        Joystick(directional: JoystickDirectional(), observer: game.player),
      );
    }
  }

  void _onInventoryChanged() {
    _hero?.weaponDamageBonus = _inventory.damageBonus;
    _saveRunAsItStands();
    if (mounted) setState(() {});
  }

  void _handlePickup(GameItem item) {
    if (!mounted) return;
    _inventory.add(item);
    _showMessage('Picked up ${item.name}');
  }

  /// Called by an enemy as it dies.
  void _handleEnemyDefeated(EnemyType type) {
    if (!mounted) return;
    final levelUp = _awardXp(type.xpReward);
    // The newer level is the one to tell. An older one still waiting its
    // turn would come after it and seem to take it back.
    if (levelUp != null) _queuedMessage = null;
    _showMessage(levelUp ?? '${type.name} defeated');
  }

  /// Gives the hero [amount] experience for a kill. Returns what to tell
  /// the player if that gained a level, and null if it did not.
  ///
  /// A run that is over earns nothing, and nor does a hero that has fallen
  /// and is still playing its death: the page is not told it is dead until
  /// that has finished.
  String? _awardXp(int amount) {
    final hero = _hero;
    if (_isDead || _hasWon || hero == null || hero.isDead) return null;
    if (_progress.gainXp(amount) == 0) return null;
    hero.levelUp(
      maxLife: _progress.maxLife,
      damageBonus: _progress.damageBonus,
    );
    return 'Level ${_progress.level}! Life and damage up';
  }

  /// Called by the boss when its fight starts and whenever its life or
  /// mood changes.
  void _handleBossStatus(BossStatus status) {
    final before = _bossStatus.value;
    _bossStatus.value = status;
    if (status.enraged && !(before?.enraged ?? false)) {
      _showMessage('${status.name} is enraged');
    }
  }

  /// Called by the boss as it dies. This is what unlocks the exit.
  void _handleBossDefeated(BossType type) {
    _bossDefeated = true;
    _bossStatus.value = null;
    // The open exit first: it is what the player has to act on.
    _showMessage(
      '${type.name} defeated. The exit is open.',
      followedBy: _awardXp(type.xpReward),
    );
  }

  /// The level attempt is over: its boss, alive or dead, goes with it. The
  /// next attempt starts with the bar hidden and the exit locked again.
  void _forgetBoss() {
    _bossDefeated = false;
    _bossStatus.value = null;
  }

  /// Shows [message] under the health bar for two seconds, and then
  /// [followedBy] for two more if there is one. A message shown meanwhile
  /// takes the place of [message] only: what was to follow comes after it
  /// instead. A run that has ended is told nothing more.
  void _showMessage(String message, {String? followedBy}) {
    _pickupMessageTimer?.cancel();
    if (followedBy != null) _queuedMessage = followedBy;
    setState(() => _pickupMessage = message);
    _pickupMessageTimer = async.Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      final next = _queuedMessage;
      _queuedMessage = null;
      if (next != null && !_isDead && !_hasWon) {
        _showMessage(next);
      } else {
        setState(() => _pickupMessage = null);
      }
    });
  }

  void _usePotion() {
    final hero = _hero;
    if (hero == null) return;
    final heal = _inventory.usePotion(
      currentLife: hero.life.value,
      maxLife: hero.life.max,
    );
    if (heal <= 0) return;
    hero.life.add(heal);
    setState(() {
      _currentLife = hero.life.value;
      _maxLife = hero.life.max;
    });
  }

  /// How many dialogs that pause the game are open.
  int _pausingDialogs = 0;

  /// Shows a dialog with the game paused, so nothing can hurt the player
  /// while they are reading it, and resumes the game when it closes.
  /// [barrierDismissible] is whether a touch outside the dialog closes it.
  Future<T?> _showPausedDialog<T>(
    WidgetBuilder builder, {
    bool barrierDismissible = true,
  }) async {
    _pausingDialogs++;
    _game?.pauseEngine();
    // The hero lets go of the direction it was being walked in. A key held
    // down as the dialog opens is let up while the dialog has the keyboard,
    // so the game never hears of it, and the hero would walk on alone when
    // the dialog closed. A key or a stick still held then is heard again.
    _hero?.onJoystickChangeDirectional(
      JoystickDirectionalEvent(directional: JoystickMoveDirectional.IDLE),
    );
    try {
      return await showDialog<T>(
        context: context,
        barrierDismissible: barrierDismissible,
        builder: builder,
      );
    } finally {
      _pausingDialogs--;
      // Once the run is over the game stays stopped behind YOU DIED or
      // VICTORY, whatever closes over it. So does the game of a page that
      // has gone: leaving for the menu closes the dialogs it left under.
      if (_pausingDialogs == 0 && !_isDead && !_hasWon && mounted) {
        _game?.resumeEngine();
      }
    }
  }

  /// Whether there is a game to pause: a level that has loaded, a hero
  /// still alive in it, a run not yet over, and no dialog already holding
  /// the game paused, the pause menu among them.
  bool get _canPause {
    final hero = _hero;
    return hero != null &&
        !hero.isDead &&
        !_isDead &&
        !_hasWon &&
        _pausingDialogs == 0;
  }

  /// Pauses the game and shows the pause menu, if there is a game to
  /// pause. However it is asked for, the button, the back button, Escape or
  /// the app going to the background, and however many of them at once,
  /// there is one menu.
  void _openPauseMenu() {
    if (!_canPause) return;
    _showPausedDialog<void>(
      (context) => PauseMenu(
        onResume: () => _closePauseMenu(context),
        // Each opens over the menu, which is there again when it closes,
        // and keeps the game paused meanwhile.
        onSettings: _openInGameSettings,
        onQuit: _quitToMenu,
      ),
      barrierDismissible: false,
    );
  }

  /// Closes the pause menu whose context is [menu], unless it has closed
  /// already or is under something else. RESUME pressed twice must not
  /// take the page under the menu away as well.
  void _closePauseMenu(BuildContext menu) {
    final route = ModalRoute.of(menu);
    if (route != null && route.isCurrent) Navigator.of(menu).pop();
  }

  /// Opens the inventory panel. The game is paused while it is open.
  Future<void> _openInventory() async {
    await _showPausedDialog<void>(
      (context) => InventoryPanel(
        inventory: _inventory,
        currentLife: () => _hero?.life.value ?? _currentLife,
        maxLife: () => _hero?.life.max ?? _maxLife,
        attackDamage: () => _hero?.attackDamage,
        onUsePotion: _usePotion,
        progress: _progress,
      ),
    );
  }

  /// Called by a level's exit. [levelIndex] is the level the exit belongs to,
  /// so a second exit tile firing after the level has changed is ignored.
  void _handleLevelExit(int levelIndex) {
    if (!mounted || _isDead || _hasWon || levelIndex != _levelIndex) return;
    if (_levelIndex < _levels.length - 1) {
      _levelStartInventory = _inventory.snapshot();
      _levelStartProgress = _progress.snapshot();
      setState(() {
        _levelIndex++;
        // The next level's hero starts whole, at the level this one reached.
        _currentLife = _progress.maxLife;
        _maxLife = _progress.maxLife;
        _gameKeyCounter++;
        _game = null;
        _gameWidget = null;
        _forgetBoss();
      });
      _saveRun();
      return;
    }
    _hasWon = true;
    // The ambience gives way to the fanfare, and stays away: the dungeon
    // is behind the winner.
    gameSounds.stopAmbience(this);
    gameSounds.play(Sfx.victory);
    // The run is finished: there is nothing left of it to continue.
    gameSaves.clearRun();
    // The run is over. Stop the game so a vent next to the exit cannot kill
    // the player behind the victory dialog.
    _game?.pauseEngine();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      // Only its button closes it: see [_runOverDialog].
      builder: (context) => _runOverDialog(
        backgroundColor: const Color(0xFF1C1510),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFE7D2A4), width: 2),
        ),
        title: const Text(
          'VICTORY',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFFE7D2A4),
            fontSize: 28,
            fontWeight: FontWeight.bold,
            letterSpacing: 4,
          ),
        ),
        content: Text(
          '${widget.character.name} escaped ${_levels[_levelIndex].name}.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8F351F),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              _quitToMenuWithoutConfirm();
            },
            child: const Text('MAIN MENU'),
          ),
        ],
      ),
    );
  }

  /// The dialog that ends a run, YOU DIED or VICTORY. The system back button
  /// must not close it: the game is stopped behind it and stays stopped, so
  /// the player would be left looking at a still picture with no TRY AGAIN.
  /// `barrierDismissible: false` only covers a tap outside the dialog.
  Widget _runOverDialog({
    required Color backgroundColor,
    required ShapeBorder shape,
    required Widget title,
    required Widget content,
    required List<Widget> actions,
  }) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: backgroundColor,
        shape: shape,
        title: title,
        content: content,
        actions: actions,
      ),
    );
  }

  void _restartLevel() {
    _inventory.restore(_levelStartInventory);
    _progress.restore(_levelStartProgress);
    // Whatever the failed attempt was saying, or was about to say, goes
    // with it: the level it announced has just been taken back.
    _pickupMessageTimer?.cancel();
    _queuedMessage = null;
    setState(() {
      _pickupMessage = null;
      _isDead = false;
      _currentLife = _progress.maxLife;
      _maxLife = _progress.maxLife;
      _gameKeyCounter++;
      _game = null;
      _gameWidget = null;
      _forgetBoss();
    });
    // Back in the dungeon: death had silenced it.
    gameSounds.startAmbience(this);
  }

  void _handleDeath() {
    // A player who has already won cannot lose the run.
    if (!mounted || _isDead || _hasWon) return;
    setState(() {
      _isDead = true;
    });
    // What was gained in the dungeon is lost with the hero: the save goes
    // back to the dungeon's start, which is what TRY AGAIN plays and what
    // MAIN MENU then CONTINUE plays too.
    _saveRun();
    // Silence under YOU DIED but for the sound of it. TRY AGAIN brings the
    // ambience back.
    gameSounds.stopAmbience(this);
    gameSounds.play(Sfx.defeat);
    // The run is over until the player chooses. Stop the game so the
    // enemies do not carry on behind the dialog.
    _game?.pauseEngine();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      // Only its buttons close it: see [_runOverDialog].
      builder: (context) => _runOverDialog(
        backgroundColor: const Color(0xFF1C1510),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFD32F2F), width: 2),
        ),
        title: const Text(
          'YOU DIED',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFFD32F2F),
            fontSize: 28,
            fontWeight: FontWeight.bold,
            letterSpacing: 4,
          ),
        ),
        content: Text(
          '${widget.character.name} fell in ${_levels[_levelIndex].name}.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _quitToMenuWithoutConfirm();
            },
            child: const Text('MAIN MENU', style: TextStyle(color: Colors.white70)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8F351F),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.of(context).pop();
              _restartLevel();
            },
            child: const Text('TRY AGAIN'),
          ),
        ],
      ),
    );
  }

  /// Opens the settings. The game is paused while they are open.
  void _openInGameSettings() {
    _showPausedDialog<void>((context) => const SettingsDialog());
  }

  void _quitToMenuWithoutConfirm() {
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const StartScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _quitToMenu() async {
    final shouldQuit = await _showPausedDialog<bool>(
      (context) => AlertDialog(
        title: const Text('Leave dungeon?'),
        content: const Text(
          'Your hero, items and level are saved. CONTINUE starts this '
          'dungeon again from its entrance.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('LEAVE'),
          ),
        ],
      ),
    );

    if (shouldQuit == true && mounted) {
      _quitToMenuWithoutConfirm();
    }
  }

  ColorFilter _getVisualColorFilter(String preset) {
    switch (preset) {
      case 'Moody Dark':
        return const ColorFilter.mode(
          Color(0x551B1B3A),
          BlendMode.darken,
        );
      case 'Sepia Vintage':
        return const ColorFilter.mode(
          Color(0x55704214),
          BlendMode.color,
        );
      case 'High Contrast':
        return const ColorFilter.mode(
          Color(0x22FFFFFF),
          BlendMode.overlay,
        );
      case 'Normal':
      default:
        return const ColorFilter.mode(
          Colors.transparent,
          BlendMode.dst,
        );
    }
  }

  /// Builds the game for the level attempt about to start. [settings] are
  /// only its starting values: what changes later reaches the running game
  /// through [_applyLiveSettings].
  Widget _buildGame(GameSettings settings) {
    final levelIndex = _levelIndex;
    final level = _levels[levelIndex];
    final boss = level.boss;
    // What the enemies, the boss and the exit of this attempt report is for
    // this attempt only. A game that has been replaced must not reach the
    // HUD of the one that replaced it, nor earn its hero anything.
    final attempt = _gameKeyCounter;
    bool isCurrent() => mounted && attempt == _gameKeyCounter;

    final controllers = <PlayerController>[];
    if (settings.showVirtualJoystick) {
      controllers.add(Joystick(directional: JoystickDirectional()));
    }
    final keyboard = Keyboard(
      config: KeyboardConfig(
        directionalKeys: [
          KeyboardDirectionalKeys.arrows(),
          KeyboardDirectionalKeys.wasd(),
        ],
      ),
    );
    controllers.add(keyboard);

    return BonfireWidget(
      // Only a new level or a retry may rebuild the game. A setting must
      // never be part of this key: it would restart the level when the
      // setting changes.
      key: ValueKey('${_levelIndex}_$_gameKeyCounter'),
      map: level.build(
        onExit: () => _handleLevelExit(levelIndex),
        onPickup: _handlePickup,
        // With a boss on the level, the exit is locked while it lives.
        isExitLocked: boss == null ? null : () => !_bossDefeated,
        onExitLocked: boss == null
            ? null
            : () {
                if (!isCurrent()) return;
                _showMessage('The exit is sealed. Defeat the ${boss.name}.');
              },
      ),
      playerControllers: controllers,
      player: HeroPlayer(
        position: level.spawnPosition,
        character: widget.character,
        tileSize: level.mapTileSize,
        sensitivity: settings.joystickSensitivity,
        onLifeUpdate: (current, max) {
          if (mounted) {
            setState(() {
              _currentLife = current;
              _maxLife = max;
            });
          }
        },
        onDeath: _handleDeath,
        weaponDamageBonus: _inventory.damageBonus,
        // The level the hero has as this attempt starts. Levels gained
        // during it reach the hero through [_awardXp].
        levelDamageBonus: _progress.damageBonus,
        maxLife: _progress.maxLife,
      ),
      backgroundColor: Colors.black,
      showCollisionArea: false,
      collisionAreaColor: Colors.blue,
      lightingColorGame: Colors.black.withValues(alpha: 0.2),
      colorFilter: GameColorFilter(),
      components: [
        for (final spawn in level.enemies)
          DungeonEnemy(
            type: spawn.type,
            bodyCentre: Vector2(
              spawn.centreX(level.mapTileSize),
              spawn.centreY(level.mapTileSize),
            ),
            tileSize: level.mapTileSize,
            onDefeated: (type) {
              if (isCurrent()) _handleEnemyDefeated(type);
            },
            onPickup: _handlePickup,
          ),
        if (boss != null)
          DungeonBoss(
            type: boss,
            tileSize: level.mapTileSize,
            onStatus: (status) {
              if (isCurrent()) _handleBossStatus(status);
            },
            onDefeated: (type) {
              if (isCurrent()) _handleBossDefeated(type);
            },
            onMinionDefeated: (type) {
              if (isCurrent()) _handleEnemyDefeated(type);
            },
            onPickup: _handlePickup,
          ),
      ],
      cameraConfig: CameraConfig(
        zoom: _cameraZoomFor(settings),
        moveOnlyMapArea: true,
      ),
      globalForces: GlobalForcesSettings(),
      onReady: (game) {
        _game = game;
        // Escape pauses. The listener goes on only now: as the game loads,
        // Bonfire gives the hero to every controller that has no listener
        // yet, and a keyboard that came with one would not move the hero.
        keyboard.addObserver(
          PauseKeyListener(() {
            if (isCurrent()) _openPauseMenu();
          }),
        );
        // Settings may have changed while the level loaded.
        _applyLiveSettings();
        // A dialog opened while the level loaded.
        if (_pausingDialogs > 0) game.pauseEngine();
      },
      autofocus: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    // The system back button never leaves a dungeon by itself: it pauses.
    // Leaving is QUIT TO MENU, which asks first. Under a dialog this is not
    // asked at all: back goes to the dialog, and closes the pause menu.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openPauseMenu();
      },
      child: _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final level = _levels[_levelIndex];

    return Scaffold(
      body: ValueListenableBuilder<GameSettings>(
        valueListenable: GameSettingsController.instance,
        builder: (context, settings, child) {
          final brightnessAlpha = (1.0 - settings.brightness).clamp(0.0, 0.88);

          return Stack(
            children: [
              ColorFiltered(
                colorFilter: _getVisualColorFilter(settings.visualPreset),
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    Colors.black.withValues(alpha: brightnessAlpha),
                    BlendMode.darken,
                  ),
                  // The same widget on every rebuild: see [_gameWidget].
                  child: _gameWidget ??= _buildGame(settings),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Flexible, and the level's name in it: with four
                          // buttons a screen 360 wide has 140 left for the
                          // name, which gives way before the row overflows.
                          Flexible(child: Row(
                            children: [
                              IconButton(
                                onPressed: _openPauseMenu,
                                tooltip: 'Pause',
                                color: const Color(0xFFE7D2A4),
                                icon: const Icon(Icons.pause_rounded),
                              ),
                              IconButton(
                                onPressed: _quitToMenu,
                                tooltip: 'Quit to main menu',
                                color: Colors.white,
                                icon: const Icon(Icons.exit_to_app_rounded),
                              ),
                              IconButton(
                                onPressed: _openInGameSettings,
                                tooltip: 'Game Settings',
                                color: const Color(0xFFE7D2A4),
                                icon: const Icon(Icons.settings_rounded),
                              ),
                              IconButton(
                                onPressed: _openInventory,
                                tooltip: 'Inventory',
                                color: const Color(0xFFE7D2A4),
                                icon: Badge(
                                  isLabelVisible: _inventory.potions > 0,
                                  label: Text('${_inventory.potions}'),
                                  child: const Icon(Icons.backpack_rounded),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Flexible(child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 160),
                                child: Text(
                                  level.name,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                                  ),
                                ),
                              )),
                            ],
                          )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.75),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE7D2A4).withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.favorite_rounded,
                                color: _currentLife > 30 ? const Color(0xFFE53935) : Colors.redAccent,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              // Flexible: on a screen too narrow for it all,
                              // the name and the two bars give way, and the
                              // life count beside them does not.
                              Flexible(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.character.name.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: widget.character.accentColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    width: 120,
                                    height: 8,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: (_currentLife / _maxLife).clamp(0.0, 1.0),
                                        backgroundColor: Colors.white12,
                                        valueColor: AlwaysStoppedAnimation<Color>(
                                          _currentLife > 30 ? const Color(0xFFE53935) : Colors.red,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  XpBar(progress: _progress),
                                ],
                              )),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    lifeText(_currentLife, _maxLife),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  LevelLabel(progress: _progress),
                                  const SizedBox(height: 1),
                                  AttackLabel(
                                    attackStat: widget.character.attackStat,
                                    inventory: _inventory,
                                    progress: _progress,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_pickupMessage != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6, left: 4),
                            child: Text(
                              _pickupMessage!,
                              style: const TextStyle(
                                color: Color(0xFFE7D2A4),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                shadows: [Shadow(blurRadius: 4, color: Colors.black)],
                              ),
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (settings.showHints)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.82),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFE7D2A4).withValues(alpha: 0.6)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFE7D2A4), size: 16),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  controlsHint(touchControls: settings.showVirtualJoystick),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Shows itself only while a boss is being fought.
              BossHealthBar(status: _bossStatus),
              if (settings.showVirtualJoystick)
                // The touch controls come and go together. These are widgets
                // of the page, so showing them does not rebuild the game.
                TouchActionButtons(
                  onAttack: () => _heroTakingOrders?.execAttack(),
                  onDefend: () => _heroTakingOrders?.execDefend(),
                ),
              if (settings.showFps)
                // Top right, level with the health bar and below the buttons.
                const SafeArea(
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Padding(
                      padding: EdgeInsets.only(top: 68, right: 12),
                      child: IgnorePointer(child: FpsCounter()),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
