import 'dart:convert';

/// What a [RunSave] may name and how large its numbers may be, so that the
/// format needs to know nothing of heroes, items or levels themselves.
class SaveCatalog {
  const SaveCatalog({
    required this.heroIds,
    required this.weaponIds,
    required this.dungeonCount,
    required this.maxLevel,
    required this.xpToNext,
  });

  /// The id of every hero there is.
  final Set<String> heroIds;

  /// The id of every weapon there is.
  final Set<String> weaponIds;

  /// How many dungeons there are. A dungeon is saved as its place in the
  /// order they are played in, from 0.
  final int dungeonCount;

  /// The highest level a hero can have.
  final int maxLevel;

  /// The experience it takes to leave a level, or nought at the highest.
  final int Function(int level) xpToNext;
}

/// The saved run, as it is written: the hero, the dungeon it had reached,
/// and what the hero carried and had become as that dungeon began. Plain
/// values and ids only, so the file means the same whatever a hero or an
/// item is called on screen.
///
/// The document is one JSON object:
///
///     {"version": 1, "hero": "dark_knight", "dungeon": 1, "potions": 2,
///      "weapons": ["ember_blade"], "equipped": "ember_blade",
///      "level": 3, "xp": 40}
///
/// Reading one never throws and never gives the game something it cannot
/// play. What is wrong with a document decides what becomes of it:
///
/// * Nothing can be made of it, or it is not known whose run it is or
///   where: there is no save. That is a document that is missing, is not
///   JSON or not an object, has no version or one this build does not know
///   (a newer build may mean anything by its fields), names a hero there is
///   not, or a dungeon there is not.
/// * The run is known and only what it carries is wrong: that part is put
///   right and the run is kept, because a potion lost is a smaller harm
///   than a run lost. Potions and the level are brought within their
///   limits, experience within what the level holds, weapons that do not
///   exist or are listed twice are dropped, and a weapon that is not
///   carried is not equipped. A field that is missing or of the wrong type
///   counts as a new hero's: none, level 1.
class RunSave {
  const RunSave({
    required this.heroId,
    required this.dungeonIndex,
    this.potions = 0,
    this.weaponIds = const [],
    this.equippedWeaponId,
    this.level = 1,
    this.xp = 0,
  });

  /// The version this build writes, and the only one it reads. Raise it
  /// when a field changes its meaning, or the dungeons their order.
  static const int version = 1;

  /// More potions than a run can gather. A save asking for more is damaged.
  static const int maxPotions = 99;

  final String heroId;
  final int dungeonIndex;
  final int potions;
  final List<String> weaponIds;

  /// The weapon in the weapon slot: one of [weaponIds], or null for none.
  final String? equippedWeaponId;
  final int level;
  final int xp;

  Map<String, Object?> toJson() {
    return {
      'version': version,
      'hero': heroId,
      'dungeon': dungeonIndex,
      'potions': potions,
      'weapons': weaponIds,
      'equipped': equippedWeaponId,
      'level': level,
      'xp': xp,
    };
  }

  String encode() => jsonEncode(toJson());

  /// The run [source] holds, or null if it holds none that can be played:
  /// see the class for which is which.
  static RunSave? decode(String? source, SaveCatalog catalog) {
    if (source == null) return null;
    try {
      final json = jsonDecode(source);
      if (json is! Map) return null;
      if (_wholeNumber(json['version']) != version) return null;

      final hero = json['hero'];
      if (hero is! String || !catalog.heroIds.contains(hero)) return null;
      final dungeon = _wholeNumber(json['dungeon']);
      if (dungeon == null || dungeon < 0 || dungeon >= catalog.dungeonCount) {
        return null;
      }

      final weapons = <String>[];
      final listed = json['weapons'];
      if (listed is List) {
        for (final weapon in listed) {
          if (weapon is String &&
              catalog.weaponIds.contains(weapon) &&
              !weapons.contains(weapon)) {
            weapons.add(weapon);
          }
        }
      }
      final equipped = json['equipped'];

      final level = (_wholeNumber(json['level']) ?? 1).clamp(
        1,
        catalog.maxLevel,
      );
      // One short of a level-up at most: reading a save gains no levels.
      final mostXp = level >= catalog.maxLevel
          ? 0
          : catalog.xpToNext(level) - 1;

      return RunSave(
        heroId: hero,
        dungeonIndex: dungeon,
        potions: (_wholeNumber(json['potions']) ?? 0).clamp(0, maxPotions),
        weaponIds: weapons,
        equippedWeaponId: equipped is String && weapons.contains(equipped)
            ? equipped
            : null,
        level: level,
        xp: (_wholeNumber(json['xp']) ?? 0).clamp(0, mostXp < 0 ? 0 : mostXp),
      );
    } catch (_) {
      // Not JSON, or damaged in a way nothing above foresaw.
      return null;
    }
  }

  /// [value] as an int if it is a whole number, however JSON wrote it
  /// (3 or 3.0), and null if it is anything else.
  static int? _wholeNumber(Object? value) {
    if (value is int) return value;
    if (value is double &&
        value.isFinite &&
        value == value.truncateToDouble()) {
      return value.toInt();
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (other is! RunSave ||
        other.heroId != heroId ||
        other.dungeonIndex != dungeonIndex ||
        other.potions != potions ||
        other.equippedWeaponId != equippedWeaponId ||
        other.level != level ||
        other.xp != xp ||
        other.weaponIds.length != weaponIds.length) {
      return false;
    }
    for (var i = 0; i < weaponIds.length; i++) {
      if (other.weaponIds[i] != weaponIds[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    heroId,
    dungeonIndex,
    potions,
    Object.hashAll(weaponIds),
    equippedWeaponId,
    level,
    xp,
  );

  @override
  String toString() =>
      'RunSave(hero: $heroId, dungeon: $dungeonIndex, potions: $potions, '
      'weapons: $weaponIds, equipped: $equippedWeaponId, level: $level, '
      'xp: $xp)';
}
