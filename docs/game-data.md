# Game data

These are the numbers the game runs on, copied from the code at commit
`7dc9017`. If this page and the code ever disagree, the code is right. Each
section names the file that holds its numbers.

Units: distances are in world pixels, and a tile is 24 pixels. Times are in
seconds.

## Heroes

Source: `lib/player/playable_character.dart`, `lib/player/hero_combat.dart`,
`lib/progression/hero_progress.dart`

| Hero | id | ATK | SPD | DEF | Art |
| --- | --- | --- | --- | --- | --- |
| Dark Knight | `dark_knight` | 5 | 4 | 5 | idle, walk, run, attack, defend, hurt, death, jump |
| Soldier | `soldier` | 4 | 3 | 4 | idle, walk |
| Orc | `orc` | 5 | 2 | 5 | idle, walk |
| Demon | `demon` | 5 | 5 | 2 | idle, walk |
| Blood Monster | `blood_monster` | 4 | 4 | 3 | idle, walk |

SPD and DEF do not change anything yet. See [Known issues](known-issues.md).

| Rule | Value |
| --- | --- |
| Damage per blow | ATK × 5 + weapon bonus + level bonus |
| Time between blows | 0.45 |
| Guard lasts | 0.6 |
| Wait before the guard can go up again | 0.4 |
| Damage that gets through a guard | 50% |
| Walking speed | 108 px/s (4.5 tiles a second) × joystick sensitivity |
| Life at level 1 | 100 |
| Life when entering the next dungeon | Full |

## Levels

| Level | XP to the next level | Total XP to reach it | Max life | Bonus damage per blow |
| --- | --- | --- | --- | --- |
| 1 | 50 | 0 | 100 | +0 |
| 2 | 100 | 50 | 110 | +2 |
| 3 | 150 | 150 | 120 | +4 |
| 4 | 200 | 300 | 130 | +6 |
| 5 | 250 | 500 | 140 | +8 |
| 6 | 300 | 750 | 150 | +10 |
| 7 | 350 | 1050 | 160 | +12 |
| 8 (max) | none | 1400 | 170 | +14 |

XP left over after a level-up counts towards the next level. At level 8, XP
stops counting.

## Enemies

Source: `lib/enemies/enemy_type.dart`

| | Blood Crawler | Vault Sentry | Orc Brute |
| --- | --- | --- | --- |
| Life | 40 | 60 | 110 |
| Damage per strike | 6 | 10 | 18 |
| Speed (px/s) | 80 | 65 | 50 |
| Notices the hero within | 144 | 132 | 120 |
| Gives up beyond (1.5 × notice) | 216 | 198 | 180 |
| Stops to strike at | 30 | 32 | 38 |
| Strike reaches (stop + 14 lunge) | 44 | 46 | 52 |
| Wind-up | 0.35 | 0.5 | 0.8 |
| Recovery after a strike | 0.7 | 0.9 | 1.1 |
| Potion drop chance | 25% | 25% | 40% |
| XP | 10 | 18 | 35 |
| Knock-back when hit | 14 | 10 | none |
| Drawn from | Blood Monster sheets, ×0.9 | Soldier sheets | Orc sheets, ×1.25 |

## Bosses

Source: `lib/enemies/boss_type.dart`

| | Vault Keeper | Forge Warden |
| --- | --- | --- |
| Dungeon | The Night Vault | The Molten Depths |
| Life | 340 | 480 |
| Strike damage | 16 | 20 |
| Speed (px/s) | 58 | 62 |
| Speed when enraged | 75 (×1.3) | 84 (×1.35) |
| Stops to strike at | 44 | 46 |
| Wind-up | 0.75 | 0.7 |
| Recovery after a strike | 1.1 (0.7 enraged) | 1.0 (0.6 enraged) |
| Slam damage | 22 | 25 |
| Slam radius | 72 (3 tiles) | 72 (3 tiles) |
| Slams when the hero is within | 60 | 60 |
| Slam warning | 1.1 | 1.0 |
| Recovery after a slam | 1.3 | 1.2 |
| First slam after | 3.5 | 3 |
| Time between slams | 7 (4.5 enraged) | 6 (3.5 enraged) |
| Enraged at | 50% life | 50% life |
| Helpers called in when enraged | 2 Vault Sentries | 2 Blood Crawlers |
| Potion drop chance | 100% | 100% |
| XP | 45 | 150 |
| Drawn from | Soldier sheets, ×2.4 | Demon sheets, ×2.6 |
| Room (tiles) | columns 36–73, rows 11–45 | columns 20–43, rows 3–16 |

The comments in `boss_type.dart` explain how each number was chosen. The
tests in `test/boss_brain_test.dart` play the fights out frame by frame to
check those reasons.

## Items

Source: `lib/inventory/inventory.dart`

| Item | id | Effect | Found |
| --- | --- | --- | --- |
| Health Potion | `health_potion` | +30 life. Can't be used at full life. | Both dungeons. Also dropped by enemies. |
| Ember Blade | `ember_blade` | +10 damage per blow while equipped | The Molten Depths |

## Hazards

Source: `lib/objects/`

| Hazard | Damage | How often | Pattern |
| --- | --- | --- | --- |
| Spike trap | 5 | Every 0.2 while you stand on it | Spikes stay up 0.35 after the last hit |
| Toxic trap | 5 | Every 0.2 while you stand on it | Same as the spike trap |
| Lava vent | 10 | Every 0.4 while you are in the flame | 1.6 quiet, 0.6 glowing, 0.8 erupting. Each vent starts at a different point in the cycle. |

A trap strikes only the hero standing on its own tile.

## XP budget

Source: `lib/enemies/enemy_spawns.dart`. The tests in
`test/progression_balance_test.dart` check these sums.

| Where | What | XP |
| --- | --- | --- |
| The Night Vault | 4 Blood Crawlers, 5 Vault Sentries, 2 Orc Brutes | 200 |
| | Vault Keeper and its 2 helpers | 45 + 36 |
| | **Total** | **281** |
| The Molten Depths | 3 Blood Crawlers, 3 Vault Sentries, 2 Orc Brutes | 154 |
| | Forge Warden's 2 helpers | 20 |
| | Forge Warden | 150 |
| | **Total** | **324** |
| **Whole run** | | **605** |

A hero who kills everything reaches the Forge Warden with 435 XP, which is
level 4, and finishes at level 5. A hero who kills only the Vault Keeper
reaches the Forge Warden at level 1.
