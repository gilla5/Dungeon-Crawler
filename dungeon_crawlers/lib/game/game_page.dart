import 'dart:async' as async;

import 'package:bonfire/bonfire.dart';
import 'package:flutter/material.dart';

import '../audio/game_audio.dart';
import '../enemies/boss_status.dart';
import '../enemies/boss_type.dart';
import '../enemies/dungeon_boss.dart';
import '../enemies/dungeon_enemy.dart';
import '../enemies/enemy_type.dart';
import '../hud/attack_label.dart';
import '../hud/boss_health_bar.dart';
import '../hud/controls_hint.dart';
import '../hud/fps_counter.dart';
import '../hud/life_text.dart';
import '../hud/pause_menu.dart';
import '../hud/touch_action_buttons.dart';
import '../hud/xp_bar.dart';
import '../inventory/inventory.dart';
import '../inventory/inventory_panel.dart';
import '../player/hero_player.dart';
import '../player/playable_character.dart';
import '../progression/hero_progress.dart';
import '../save/game_saves.dart';
import '../save/run_checkpoint.dart';
import '../settings/game_settings.dart';
import 'dungeon_levels.dart';
import '../menu/start_screen.dart';
import '../settings/settings_dialog.dart';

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
    final tileSize = dungeonLevels[_levelIndex].mapTileSize;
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
    if (_levelIndex < dungeonLevels.length - 1) {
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
          '${widget.character.name} escaped ${dungeonLevels[_levelIndex].name}.',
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
          '${widget.character.name} fell in ${dungeonLevels[_levelIndex].name}.',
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
    final level = dungeonLevels[levelIndex];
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
    final level = dungeonLevels[_levelIndex];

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
