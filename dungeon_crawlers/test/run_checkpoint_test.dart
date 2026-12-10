import 'package:bonfire/bonfire.dart';
import 'package:bonfire/map/spritefusion/builder/spritefusion_world_builder.dart';
import 'package:bonfire/map/spritefusion/model/spritefucion_map.dart';
import 'package:dungeon_crawlers/inventory/inventory.dart';
import 'package:dungeon_crawlers/maps/molten_depths_map.dart';
import 'package:dungeon_crawlers/maps/night_vault_map.dart';
import 'package:dungeon_crawlers/objects/item_pickup.dart';
import 'package:dungeon_crawlers/player/playable_character.dart';
import 'package:dungeon_crawlers/progression/hero_progress.dart';
import 'package:dungeon_crawlers/save/run_checkpoint.dart';
import 'package:dungeon_crawlers/save/run_save.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = saveCatalog(dungeonCount: 2);

  /// [run] written to a save and read back from it.
  RunCheckpoint? savedAndRead(RunCheckpoint run) {
    final read = RunSave.decode(runSaveOf(run).encode(), catalog);
    return read == null ? null : runCheckpointOf(read);
  }

  group('what a save calls things', () {
    test(
      'the heroes: these ids are in players\' saves and must not change',
      () {
        expect(
          {for (final hero in playableCharacters) hero.name: hero.id},
          {
            'Dark Knight': 'dark_knight',
            'Soldier': 'soldier',
            'Orc': 'orc',
            'Demon': 'demon',
            'Blood Monster': 'blood_monster',
          },
        );
      },
    );

    test('the items: these ids are in players\' saves and must not change', () {
      expect(healthPotion.id, 'health_potion');
      expect(emberBlade.id, 'ember_blade');
    });

    test('no two heroes share an id, and each id finds its hero', () {
      final ids = {for (final hero in playableCharacters) hero.id};

      expect(ids, hasLength(playableCharacters.length));
      for (final hero in playableCharacters) {
        expect(heroWithId(hero.id), same(hero));
      }
      expect(heroWithId('wizard'), isNull);
      // The name on screen is not the id.
      expect(heroWithId('Dark Knight'), isNull);
    });

    test('no two weapons share an id, and each id finds its weapon', () {
      final ids = {for (final weapon in saveableWeapons) weapon.id};

      expect(ids, hasLength(saveableWeapons.length));
      for (final weapon in saveableWeapons) {
        expect(weapon.kind, ItemKind.weapon);
        expect(weaponWithId(weapon.id), same(weapon));
      }
      expect(weaponWithId('bow'), isNull);
      // A potion is counted, not listed.
      expect(weaponWithId(healthPotion.id), isNull);
    });

    testWidgets('every weapon a dungeon holds can be saved', (tester) async {
      final builders = {
        nightVaultMapAsset: nightVaultObjectsBuilder(
          onExit: () {},
          onPickup: (_) {},
        ),
        moltenDepthsMapAsset: moltenDepthsObjectsBuilder(
          onExit: () {},
          onPickup: (_) {},
        ),
      };

      for (final MapEntry(key: asset, value: objects) in builders.entries) {
        final data = await tester.runAsync(
          () => SpritefusionWorldBuilder(
            WorldMapReader.fromAsset<SpritefusionMap>(asset),
            onError: null,
            objectsBuilder: objects,
          ).build(),
        );
        final weapons = (data!.components ?? [])
            .whereType<ItemPickup>()
            .map((pickup) => pickup.item)
            .where((item) => item.kind == ItemKind.weapon);

        for (final weapon in weapons) {
          expect(saveableWeapons, contains(weapon), reason: weapon.name);
        }
      }
    });
  });

  group('the rules a save is read by', () {
    test('are the game\'s own', () {
      expect(catalog.heroIds, {for (final hero in playableCharacters) hero.id});
      expect(catalog.weaponIds, {emberBlade.id});
      expect(catalog.dungeonCount, 2);
      expect(catalog.maxLevel, HeroProgress.maxLevel);
      for (var level = 1; level <= HeroProgress.maxLevel; level++) {
        expect(catalog.xpToNext(level), HeroProgress.xpToNext(level));
      }
    });

    test('never ask for more than the hero\'s progress will take', () {
      // Whatever a save is read as, the game takes it as it is.
      for (var level = -2; level <= HeroProgress.maxLevel + 2; level++) {
        for (final xp in [-10, 0, 49, 50, 149, 150, 400, 1 << 40]) {
          final read = RunSave.decode(
            '{"version": 1, "hero": "orc", "dungeon": 0, '
            '"level": $level, "xp": $xp}',
            catalog,
          )!;
          final progress = HeroProgress(level: read.level, xp: read.xp);

          expect(progress.level, read.level);
          expect(progress.xp, read.xp);
        }
      }
    });
  });

  group('a run that is saved', () {
    test('comes back as it was, for every hero and either dungeon', () {
      for (final hero in playableCharacters) {
        for (final levelIndex in [0, 1]) {
          final read = savedAndRead(
            RunCheckpoint(
              character: hero,
              levelIndex: levelIndex,
              inventory: const InventorySnapshot(
                potions: 3,
                weapons: [emberBlade],
                equippedWeapon: emberBlade,
              ),
              progress: const ProgressSnapshot(level: 4, xp: 125),
            ),
          )!;

          expect(read.character, same(hero));
          expect(read.levelIndex, levelIndex);
          expect(read.inventory.potions, 3);
          expect(read.inventory.weapons, [emberBlade]);
          expect(read.inventory.equippedWeapon, same(emberBlade));
          expect(read.progress, const ProgressSnapshot(level: 4, xp: 125));
        }
      }
    });

    test('comes back with a weapon carried and not equipped', () {
      final read = savedAndRead(
        const RunCheckpoint(
          character: darkKnightCharacter,
          levelIndex: 1,
          inventory: InventorySnapshot(
            potions: 0,
            weapons: [emberBlade],
            equippedWeapon: null,
          ),
          progress: ProgressSnapshot(),
        ),
      )!;

      expect(read.inventory.weapons, [emberBlade]);
      expect(read.inventory.equippedWeapon, isNull);
    });

    test('comes back as a new run when it is one', () {
      final read = savedAndRead(
        const RunCheckpoint(
          character: darkKnightCharacter,
          levelIndex: 0,
          inventory: InventorySnapshot.empty(),
          progress: ProgressSnapshot(),
        ),
      )!;

      expect(read.inventory.potions, 0);
      expect(read.inventory.weapons, isEmpty);
      expect(read.inventory.equippedWeapon, isNull);
      expect(read.progress, const ProgressSnapshot());
    });

    test('is written with ids and the dungeon\'s place, not with names', () {
      final save = runSaveOf(
        const RunCheckpoint(
          character: darkKnightCharacter,
          levelIndex: 1,
          inventory: InventorySnapshot(
            potions: 2,
            weapons: [emberBlade],
            equippedWeapon: emberBlade,
          ),
          progress: ProgressSnapshot(level: 3, xp: 40),
        ),
      );

      expect(
        save,
        const RunSave(
          heroId: 'dark_knight',
          dungeonIndex: 1,
          potions: 2,
          weaponIds: ['ember_blade'],
          equippedWeaponId: 'ember_blade',
          level: 3,
          xp: 40,
        ),
      );
    });

    test('can be restored into an inventory, which then hits harder', () {
      final read = savedAndRead(
        const RunCheckpoint(
          character: darkKnightCharacter,
          levelIndex: 1,
          inventory: InventorySnapshot(
            potions: 1,
            weapons: [emberBlade],
            equippedWeapon: emberBlade,
          ),
          progress: ProgressSnapshot(),
        ),
      )!;
      final inventory = Inventory()..restore(read.inventory);

      expect(inventory.potions, 1);
      expect(inventory.equippedWeapon, same(emberBlade));
      expect(inventory.damageBonus, emberBlade.damageBonus);
      // It is carried once: picking the same blade up again adds nothing.
      inventory.add(emberBlade);
      expect(inventory.weapons, hasLength(1));
    });
  });

  group('a save that names what there is not', () {
    test('has no run in it if the hero is unknown', () {
      expect(
        runCheckpointOf(const RunSave(heroId: 'wizard', dungeonIndex: 0)),
        isNull,
      );
    });

    test('loses a weapon that is unknown, and does not equip it', () {
      final run = runCheckpointOf(
        const RunSave(
          heroId: 'orc',
          dungeonIndex: 0,
          weaponIds: ['bow', 'ember_blade'],
          equippedWeaponId: 'bow',
        ),
      )!;

      expect(run.inventory.weapons, [emberBlade]);
      expect(run.inventory.equippedWeapon, isNull);
    });

    test('does not equip a weapon that is not carried', () {
      final run = runCheckpointOf(
        const RunSave(
          heroId: 'orc',
          dungeonIndex: 0,
          equippedWeaponId: 'ember_blade',
        ),
      )!;

      expect(run.inventory.weapons, isEmpty);
      expect(run.inventory.equippedWeapon, isNull);
    });
  });
}
