import '../inventory/inventory.dart';
import '../player/playable_character.dart';
import '../progression/hero_progress.dart';
import 'run_save.dart';

/// A run as one of its dungeons began: who is playing, which dungeon, and
/// what the hero carried and had become on walking in. It is what TRY AGAIN
/// goes back to, and so it is what is saved: CONTINUE starts that dungeon
/// again from its beginning. Nothing later is saved, or leaving and coming
/// back would be a way to have a dungeon's potions and experience twice.
class RunCheckpoint {
  const RunCheckpoint({
    required this.character,
    required this.levelIndex,
    required this.inventory,
    required this.progress,
  });

  final PlayableCharacter character;

  /// The dungeon, by its place in the order they are played in.
  final int levelIndex;
  final InventorySnapshot inventory;
  final ProgressSnapshot progress;
}

/// Every weapon a save may hold. A weapon that is not here is dropped from
/// a save when it is read, so a new one has to be added.
const saveableWeapons = <GameItem>[emberBlade];

/// The hero saved as [id], or null if there is none.
PlayableCharacter? heroWithId(String id) {
  for (final character in playableCharacters) {
    if (character.id == id) return character;
  }
  return null;
}

/// The weapon saved as [id], or null if there is none.
GameItem? weaponWithId(String id) {
  for (final weapon in saveableWeapons) {
    if (weapon.id == id) return weapon;
  }
  return null;
}

/// What a save may hold in a game of [dungeonCount] dungeons.
SaveCatalog saveCatalog({required int dungeonCount}) {
  return SaveCatalog(
    heroIds: {for (final character in playableCharacters) character.id},
    weaponIds: {for (final weapon in saveableWeapons) weapon.id},
    dungeonCount: dungeonCount,
    maxLevel: HeroProgress.maxLevel,
    xpToNext: HeroProgress.xpToNext,
  );
}

/// [run] as it is written to a save.
RunSave runSaveOf(RunCheckpoint run) {
  return RunSave(
    heroId: run.character.id,
    dungeonIndex: run.levelIndex,
    potions: run.inventory.potions,
    weaponIds: [for (final weapon in run.inventory.weapons) weapon.id],
    equippedWeaponId: run.inventory.equippedWeapon?.id,
    level: run.progress.level,
    xp: run.progress.xp,
  );
}

/// The run [save] describes, or null if its hero does not exist. A weapon
/// that does not exist is left out. Neither happens to a save that
/// [RunSave.decode] read with [saveCatalog].
RunCheckpoint? runCheckpointOf(RunSave save) {
  final character = heroWithId(save.heroId);
  if (character == null) return null;
  final weapons = [
    for (final id in save.weaponIds) ?weaponWithId(id),
  ];
  final equippedId = save.equippedWeaponId;
  final equipped = equippedId == null ? null : weaponWithId(equippedId);
  return RunCheckpoint(
    character: character,
    levelIndex: save.dungeonIndex,
    inventory: InventorySnapshot(
      potions: save.potions,
      weapons: weapons,
      equippedWeapon: weapons.contains(equipped) ? equipped : null,
    ),
    progress: ProgressSnapshot(level: save.level, xp: save.xp),
  );
}
