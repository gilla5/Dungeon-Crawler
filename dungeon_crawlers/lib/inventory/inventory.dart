import 'package:flutter/material.dart';

enum ItemKind { potion, weapon }

/// A kind of item that can be found in the dungeon.
class GameItem {
  const GameItem({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.kind,
    this.healAmount = 0,
    this.damageBonus = 0,
  });

  /// What a save calls this item. It must never change, and no two items
  /// may share one: [name] is free to be reworded, this is not.
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final ItemKind kind;

  /// Life restored when a potion is used.
  final double healAmount;

  /// Melee damage added while a weapon is equipped.
  final double damageBonus;
}

const healthPotion = GameItem(
  id: 'health_potion',
  name: 'Health Potion',
  description: 'Restores 30 HP',
  icon: Icons.local_drink_rounded,
  kind: ItemKind.potion,
  healAmount: 30,
);

const emberBlade = GameItem(
  id: 'ember_blade',
  name: 'Ember Blade',
  description: '+10 damage',
  icon: Icons.whatshot_rounded,
  kind: ItemKind.weapon,
  damageBonus: 10,
);

/// An [Inventory]'s contents at one moment, used to undo a failed level.
class InventorySnapshot {
  const InventorySnapshot({
    required this.potions,
    required this.weapons,
    required this.equippedWeapon,
  });

  /// What a hero carries at the start of a new run: nothing.
  const InventorySnapshot.empty()
    : potions = 0,
      weapons = const [],
      equippedWeapon = null;

  final int potions;
  final List<GameItem> weapons;
  final GameItem? equippedWeapon;
}

/// What the player carries during one run: potions, weapons, and the single
/// equipped weapon slot. Notifies listeners on every change.
class Inventory extends ChangeNotifier {
  int _potions = 0;
  final List<GameItem> _weapons = [];
  GameItem? _equippedWeapon;

  int get potions => _potions;
  List<GameItem> get weapons => List.unmodifiable(_weapons);
  GameItem? get equippedWeapon => _equippedWeapon;

  /// Weapons carried but not in the weapon slot.
  List<GameItem> get carriedWeapons =>
      _weapons.where((w) => w != _equippedWeapon).toList();

  double get damageBonus => _equippedWeapon?.damageBonus ?? 0;

  void add(GameItem item) {
    switch (item.kind) {
      case ItemKind.potion:
        _potions++;
      case ItemKind.weapon:
        if (_weapons.contains(item)) return;
        _weapons.add(item);
    }
    notifyListeners();
  }

  bool canUsePotion({required double currentLife, required double maxLife}) {
    return _potions > 0 && currentLife > 0 && currentLife < maxLife;
  }

  /// Uses one potion and returns the life to restore, or 0 if none was used
  /// (no potions left, already at full life, or dead).
  double usePotion({required double currentLife, required double maxLife}) {
    if (!canUsePotion(currentLife: currentLife, maxLife: maxLife)) return 0;
    _potions--;
    notifyListeners();
    return healthPotion.healAmount;
  }

  void equip(GameItem weapon) {
    if (!_weapons.contains(weapon) || _equippedWeapon == weapon) return;
    _equippedWeapon = weapon;
    notifyListeners();
  }

  void unequip() {
    if (_equippedWeapon == null) return;
    _equippedWeapon = null;
    notifyListeners();
  }

  InventorySnapshot snapshot() {
    return InventorySnapshot(
      potions: _potions,
      weapons: List.of(_weapons),
      equippedWeapon: _equippedWeapon,
    );
  }

  void restore(InventorySnapshot snapshot) {
    _potions = snapshot.potions;
    _weapons
      ..clear()
      ..addAll(snapshot.weapons);
    _equippedWeapon = snapshot.equippedWeapon;
    notifyListeners();
  }
}
