import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dungeon_crawlers/enemies/enemy_spawns.dart';
import 'package:dungeon_crawlers/enemies/enemy_type.dart';
import 'package:flutter_test/flutter_test.dart';

const _tile = 24.0;

/// What the spawn lists are checked against, for one level.
class _Level {
  const _Level({
    required this.name,
    required this.mapFile,
    required this.spawns,
    required this.solidLayers,
    required this.objectLayers,
    required this.spawnRoom,
  });

  final String name;
  final String mapFile;
  final List<EnemySpawn> spawns;

  /// The layers Bonfire gives a collision box per tile.
  final Set<String> solidLayers;

  /// The layers that become traps, vents, pickups and exits.
  final Set<String> objectLayers;

  /// The room the hero starts in, in tiles, as (left, top, right, bottom)
  /// inclusive. Other tests walk the hero all over it and count on being
  /// left alone.
  final (int, int, int, int) spawnRoom;
}

const _levels = [
  _Level(
    name: 'The Night Vault',
    mapFile: 'assets/images/night_vault/map.json',
    spawns: nightVaultEnemySpawns,
    solidLayers: {'Layer_1', 'Props'},
    objectLayers: {'SpikeTraps', 'ToxicTraps', 'Exit', 'Potions'},
    spawnRoom: (22, 55, 29, 63),
  ),
  _Level(
    name: 'The Molten Depths',
    mapFile: 'assets/images/molten_depths/map.json',
    spawns: moltenDepthsEnemySpawns,
    solidLayers: {'Layer_1', 'Lava', 'Props'},
    objectLayers: {'Vents', 'Exit', 'Potions', 'Weapons'},
    spawnRoom: (42, 68, 51, 75),
  ),
];

/// The tiles of each layer of a map file, by layer name.
Map<String, Set<(int, int)>> _tilesByLayer(Map<String, dynamic> map) {
  return {
    for (final layer in (map['layers'] as List).cast<Map<String, dynamic>>())
      layer['name'] as String: {
        for (final tile
            in (layer['tiles'] as List).cast<Map<String, dynamic>>())
          (tile['x'] as int, tile['y'] as int),
      },
  };
}

/// Distance in pixels between the middles of two tiles.
double _distance((int, int) a, (int, int) b) {
  return sqrt(pow(a.$1 - b.$1, 2) + pow(a.$2 - b.$2, 2)) * _tile;
}

/// Distance in pixels from the middle of [tile] to the nearest edge of the
/// block of tiles [room]; 0 inside it.
double _distanceToRoom((int, int) tile, (int, int, int, int) room) {
  final x = tile.$1 * _tile + _tile / 2;
  final y = tile.$2 * _tile + _tile / 2;
  final dx = max(max(room.$1 * _tile - x, x - (room.$3 + 1) * _tile), 0.0);
  final dy = max(max(room.$2 * _tile - y, y - (room.$4 + 1) * _tile), 0.0);
  return sqrt(dx * dx + dy * dy);
}

void main() {
  for (final level in _levels) {
    group(level.name, () {
      late Map<String, dynamic> map;
      late Map<String, Set<(int, int)>> layers;
      late Set<(int, int)> solid;
      late Set<(int, int)> objects;

      setUpAll(() {
        map = jsonDecode(
          File(level.mapFile).readAsStringSync(),
        ) as Map<String, dynamic>;
        layers = _tilesByLayer(map);
        solid = {for (final name in level.solidLayers) ...layers[name]!};
        objects = {for (final name in level.objectLayers) ...layers[name]!};
      });

      bool isFloor((int, int) tile) {
        return layers['Base']!.contains(tile) && !solid.contains(tile);
      }

      test('the solid layers are the ones this test thinks they are', () {
        final colliders = {
          for (final layer
              in (map['layers'] as List).cast<Map<String, dynamic>>())
            if (layer['collider'] == true) layer['name'] as String,
        };

        expect(colliders, level.solidLayers);
        expect(layers.keys, containsAll(level.objectLayers));
      });

      test('there are enemies, and no two share a tile', () {
        final tiles = [for (final s in level.spawns) (s.tileX, s.tileY)];

        expect(tiles.length, greaterThanOrEqualTo(8));
        expect(tiles.toSet(), hasLength(tiles.length));
        for (var i = 0; i < tiles.length; i++) {
          for (var j = i + 1; j < tiles.length; j++) {
            expect(
              _distance(tiles[i], tiles[j]),
              greaterThanOrEqualTo(3 * _tile),
              reason: '${tiles[i]} and ${tiles[j]} start on top of each other',
            );
          }
        }
      });

      test('every enemy stands on open floor, clear on all sides', () {
        for (final spawn in level.spawns) {
          for (var dx = -1; dx <= 1; dx++) {
            for (var dy = -1; dy <= 1; dy++) {
              final tile = (spawn.tileX + dx, spawn.tileY + dy);
              expect(
                isFloor(tile),
                isTrue,
                reason:
                    '${spawn.type.name} at (${spawn.tileX}, ${spawn.tileY}): '
                    '$tile is not floor',
              );
            }
          }
        }
      });

      test('no enemy stands on or beside a trap, a pickup or the exit', () {
        for (final spawn in level.spawns) {
          for (var dx = -1; dx <= 1; dx++) {
            for (var dy = -1; dy <= 1; dy++) {
              final tile = (spawn.tileX + dx, spawn.tileY + dy);
              expect(
                objects.contains(tile),
                isFalse,
                reason:
                    '${spawn.type.name} at (${spawn.tileX}, ${spawn.tileY}) '
                    'is next to the object on $tile',
              );
            }
          }
        }
      });

      test('no enemy can notice a hero anywhere in the starting room', () {
        for (final spawn in level.spawns) {
          final distance = _distanceToRoom((
            spawn.tileX,
            spawn.tileY,
          ), level.spawnRoom);

          // Two tiles to spare: the hero's body is a tile wide, and so is
          // the wall face along the top of a room.
          expect(
            distance,
            greaterThan(spawn.type.noticeRadius + 2 * _tile),
            reason:
                '${spawn.type.name} at (${spawn.tileX}, ${spawn.tileY}) is '
                '${(distance / _tile).toStringAsFixed(1)} tiles from the '
                'starting room',
          );
        }
      });

      test('the weak come first and the tough last, with every type '
          'in between', () {
        expect(level.spawns.first.type, enemyTypes.first);
        expect(level.spawns.last.type, enemyTypes.last);
        for (final type in enemyTypes) {
          expect(
            level.spawns.where((s) => s.type == type).length,
            greaterThanOrEqualTo(2),
            reason: type.name,
          );
        }
      });

      test('a tile centre is the middle of its 24-pixel tile', () {
        final spawn = level.spawns.first;

        expect(spawn.centreX(_tile), spawn.tileX * 24 + 12);
        expect(spawn.centreY(_tile), spawn.tileY * 24 + 12);
      });
    });
  }

  test('the potion room of the Night Vault is left empty', () {
    // Another test stands the hero on the potion, on tile (25, 88), and
    // counts on nothing coming for it.
    for (final spawn in nightVaultEnemySpawns) {
      expect(
        _distance((spawn.tileX, spawn.tileY), (25, 88)),
        greaterThan(spawn.type.noticeRadius + _tile),
        reason: '${spawn.type.name} at (${spawn.tileX}, ${spawn.tileY})',
      );
    }
  });

  test('the Molten Depths leaves the middle of the forge room to the boss', () {
    for (final spawn in moltenDepthsEnemySpawns) {
      expect(
        _distance((spawn.tileX, spawn.tileY), (31, 12)),
        greaterThanOrEqualTo(3 * _tile),
      );
    }
  });
}
