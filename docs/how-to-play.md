# How to play

Pick a hero, fight your way through each dungeon, kill its boss, and walk out
through the exit. Escape The Molten Depths to win.

## Menus

### Start screen

- **CONTINUE** appears only when a run is saved. It shows the hero, the
  dungeon and the hero's level, for example `Dark Knight · The Molten Depths ·
  LV 3`. It starts that dungeon again from its entrance, with everything the
  hero had.
- **PLAY** opens the dungeon choice.
- **SETTINGS** opens the settings (see [Settings](#settings)).
- **CHARACTERS** opens a gallery of the five heroes.

### Choosing a dungeon and a hero

1. Pick The Night Vault (the first dungeon) or The Molten Depths (the
   second). Starting at The Molten Depths skips the first dungeon.
2. Pick a hero and start. If a run is already saved, the game warns you that a
   new run replaces it. Choose **START NEW RUN** to go ahead or **CANCEL** to
   keep it.

## Controls

| Action | Keyboard | Touch |
| --- | --- | --- |
| Move | WASD or arrow keys | Joystick, bottom left |
| Attack | Space | Sword button |
| Block | Shift or F | Shield button |
| Pause | Esc | Pause icon, top bar (Android: back button) |
| Inventory | | Backpack icon, top bar |
| Settings | | Gear icon, top bar |
| Quit to menu | | Exit icon, top bar |

The on-screen joystick and buttons can be turned off in the settings. A line
at the bottom of the screen names the controls you are using. It can also be
turned off in the settings.

The game pauses by itself when the app goes to the background, and when the
inventory, the settings or the pause menu is open.

## Fighting

- **Attack.** Each swing hits whatever is in front of the hero. You can swing
  again after 0.45 seconds.
- **Block.** A raised guard lasts 0.6 seconds and halves the damage of any hit
  that lands during it. It then needs 0.4 seconds before it can be raised
  again, so time it. Holding the button down does not keep it up.
- **Read the wind-up.** Every enemy pauses before it strikes. In that moment
  you can step back out of reach or raise your guard. After a strike, the
  enemy stands still for a moment, and that is your chance to hit back.
- **Life.** The bar in the top left shows your life. At 30 or less it turns a
  brighter red. If it reaches zero you die (see
  [Dying](#dying-and-trying-again)).
- **Colours on the hero.** A coloured wash on the hero means the guard is
  up. A flash means the hero was hit (the Dark Knight plays a hurt
  animation instead). A glow means the hero gained a level.

## Heroes

| Hero | ATK | SPD | DEF | Damage per blow at level 1 |
| --- | --- | --- | --- | --- |
| Dark Knight | 5 | 4 | 5 | 25 |
| Soldier | 4 | 3 | 4 | 20 |
| Orc | 5 | 2 | 5 | 25 |
| Demon | 5 | 5 | 2 | 25 |
| Blood Monster | 4 | 4 | 3 | 20 |

Only ATK changes how a hero plays: each point is worth 5 damage. SPD and DEF
are shown on the hero screens but do not change anything yet. Every hero
walks at the same speed and takes the same damage. See
[Known issues](known-issues.md).

Only the Dark Knight has its own attack, block, hurt and death animations.
The other heroes have only idle and walk art. They fight the same way, and
they flash when they are hit.

## The dungeons

**The Night Vault** is a silent vault full of floor traps. You start in the
top-left room and work your way through trap rooms and galleries to the great
hall at the top. The Vault Keeper waits there, in front of the exit.

**The Molten Depths** is a lava dungeon. Lava blocks you like a wall. Floor
vents erupt on a timer. You start in the safe room at the south end and climb
north to the forge room, where the Forge Warden guards the exit. The Ember
Blade lies somewhere along the way.

Leaving The Night Vault takes you straight into The Molten Depths. Your hero
arrives at full life and keeps their level and everything they carry.

### Floor hazards

| Hazard | Where | What it does |
| --- | --- | --- |
| Spike trap | The Night Vault | Raises spikes while you stand on it: 5 damage every 0.2 seconds |
| Toxic trap | The Night Vault | Works like the spike trap, with the same damage, but looks different |
| Lava vent | The Molten Depths | Glows for 0.6 seconds, then erupts for 0.8 seconds: 10 damage every 0.4 seconds while you are in the flame |

## Enemies

| Enemy | What to expect |
| --- | --- |
| **Blood Crawler** | Fast and frail. It reaches you first, hits lightly and dies in two blows. |
| **Vault Sentry** | The all-rounder. It takes three blows to kill, and its strike is worth blocking. |
| **Orc Brute** | Slow, tough and hits hard. Its wind-up is longer than your guard lasts, so wait before you block. It is too heavy to knock back. |

Enemies notice you when you come close and chase you, and they give up if you
get far enough away. Enemies have no pathfinding, so they can get stuck
behind corners. Any enemy may drop a health potion when it dies.

## Bosses

Each dungeon's exit stays locked until its boss is dead. If you walk onto the
exit early, a message names the boss you have to defeat. Once the boss is
dead, the exit opens.

Once the boss notices you, a bar shows its life. On a wide screen it sits at
the top right. On a narrow screen it runs across the middle, below your own
health.

Both bosses fight the same way:

- **Strike.** A heavy blow, like an ordinary enemy's but harder.
- **Ground slam.** A ring appears on the floor around the boss. Walk out of it
  before it comes down. After a slam, the boss stands still for a moment.
- **Rage.** At half life the boss becomes **ENRAGED**. It moves faster, rests
  less and slams more often, and it calls in two helpers once.
- **Its room.** A boss never leaves its room. If you step out the door, it
  backs off and waits.

| Boss | Dungeon | Helpers it calls in |
| --- | --- | --- |
| **Vault Keeper** | The Night Vault | Two Vault Sentries |
| **Forge Warden** | The Molten Depths | Two Blood Crawlers |

The Vault Keeper is the easier of the two. Both always drop a health potion.

## Items and inventory

| Item | Where | Effect |
| --- | --- | --- |
| **Health Potion** | Lying in both dungeons, and dropped by enemies | Restores 30 life |
| **Ember Blade** | The Molten Depths | +10 damage per blow while equipped |

Walk onto an item to pick it up. Open the inventory with the backpack icon to
drink a potion or to equip or unequip the Ember Blade. You cannot drink a
potion at full life.

## Levels and experience

Every kill gives experience (XP). The bar under your life fills as you gain
it. Each level takes 50 XP more than the one before: 50 to reach level 2, 100
more for level 3, and so on.

Each level gives you **+10 maximum life** and **+2 damage per blow**.

A hero who fights everything reaches the Forge Warden at level 4 and finishes
at level 5. A hero who runs past everything except the Vault Keeper reaches
the Forge Warden at level 1. See [Game data](game-data.md) for the full
table.

## Dying and trying again

When you die, **YOU DIED** offers two choices:

- **TRY AGAIN** restarts the current dungeon from its entrance. You get back
  the level, XP and items you had when you entered it.
- **MAIN MENU** ends the session. CONTINUE on the start screen gives you the
  same restart.

## Saving

The game saves by itself. There is no save button.

- It saves when you enter a dungeon, and again whenever your items, level or
  XP change.
- **CONTINUE** always starts you at the entrance of the dungeon you were in.
  You keep everything your hero had. The dungeon resets: its enemies and items
  are all back.
- After a death, the save goes back to how you entered that dungeon.
- Winning removes the save, because the run is over.

## Pausing and quitting

The pause menu has **RESUME**, **SETTINGS** and **QUIT TO MENU**. The exit
icon in the top bar asks you to confirm with **LEAVE** or **CANCEL**. Your run
stays saved either way.

## Settings

Changes take effect when you press **SAVE & CLOSE**. **RESET** puts every
setting back to its default.

| Tab | Setting | Range | Default |
| --- | --- | --- | --- |
| Controls | Joystick sensitivity (your walking speed) | 0.5x to 2x | 1x |
| Controls | On-screen controls | on/off | on |
| Display | Dungeon brightness | 10% to 100% | 60% |
| Display | Camera zoom | 0.8x to 1.5x | 1x |
| Display | Visual style | Normal, Moody Dark, Sepia Vintage, High Contrast | Normal |
| Audio | Master volume | 0% to 100% | 80% |
| Audio | Sound effects | 0% to 100% | 80% |
| Gameplay | Hints and tips | on/off | on |
| Gameplay | FPS counter | on/off | off |

When you let go of a volume slider, the game plays one sword hit at the new
volume. At a camera zoom of 1x, the screen shows 16 tiles across its longer
side.
