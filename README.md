<p align="center">
  <img src="media/logo.png" alt="Standard logo: a banner bearing a directional pad" width="200">
</p>

<h1 align="center">Standard</h1>

<p align="center">
  One setup for controller and keyboard in World of Warcraft Forever.
</p>

<p align="center">
  <a href="https://github.com/boydbuchanan/Standard/releases/latest"><img src="https://img.shields.io/github/v/release/boydbuchanan/Standard?label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/WoW%20Forever-1.60.1-b8860b" alt="World of Warcraft Forever 1.60.1">
</p>

<p align="center">
  <a href="https://github.com/boydbuchanan/Standard/releases/latest/download/Standard.zip"><b>Download</b></a> ·
  <a href="https://github.com/boydbuchanan/Standard/releases">Releases</a> ·
  <a href="#installation">Installation</a> ·
  <a href="#controls">Controls</a> ·
  <a href="https://github.com/boydbuchanan/Standard/issues">Report an issue</a>
</p>

---

Standard gives a controller and a keyboard with mouse the same layout, so you can switch between them, or share the game with someone who prefers the other, without learning two sets of controls. It keeps the game's own look, and there is nothing to set up.

## Features

### Action bars

- Four bars of the same buttons: nothing held, left trigger (Shift), right trigger (Alt), or both.
- Shown as rows of square buttons, or drawn like a controller.
- Show all four bars, or only the one in use.
- One size setting for the whole interface, 80% to 150%.

### Menus and windows

- Start opens a grid of the game's menus, drawn as a D-pad: push a direction, or two for a corner. Triggers with Start and Select open the common ones directly.
- One menu for food, drink, potions, bandages and buffs, with the best of each picked for you.
- Class and pet menus on the trigger and shoulder buttons.
- The D-pad moves through the game's windows: A presses, B closes, and the shoulders change tabs. With two windows open, a trigger and a shoulder go from one to the other.
- A bar under every menu and window shows what the buttons do.
- Tips and tutorials close with B.
- At a vendor the highlight starts on selling your junk. At a trainer, picking a skill goes on to Train, and X trains the chosen skill.
- Press Y on a spell, macro or usable item to put it on a button.
- Move actions around your bars with the controller: press a button to pick up what is on it, then press where it goes. What was there comes into your hand.
- Emotes, with Sit straight down: LT + RT + D-pad down, then down again.
- Tracking for every class: whatever your class, race and professions can find.
- Social, loot method and target icons are on the second tab of the menu grid.
- Warlock grimoires you still need are marked at the vendor.
- Put any of Standard's actions on a button without dragging: pick it, then press the button.
- Free bag spaces are counted on the Bags button.

### Standard Bags

Included. To use another bag addon, turn Standard Bags off in the game's AddOns list.

- The game's bag window, with tabs for Recovery, Buffs and Reagents.
- Equipped bags, quivers and profession bags shown separately. Press Y on a bag to take it off or move it.
- A delete button that offers your cheapest junk, stack and reagent, to make room. At a vendor it sells the junk instead.
- Hold a trigger to jump to the buttons above the bags.

### Standard Context

Included. To keep the game's own quest list, turn Standard Context off in the game's AddOns list.

- A list of what is near you takes the place of the game's: only this region's quests. A zone's map takes in some of its neighbors, and quests over there are listed below, under that zone's own name. There is nothing to click or set.
- Quests whose map area you are standing in are on top, shaded blue. The rest are closest first, by the nearest edge of their areas. The order holds during a fight.
- Finished quests are one line each at the bottom, the first left off when there is no room.
- A quest's item is beside it. **LT + right stick click** (Shift+G) uses the top one's.
- In a dungeon it lists that dungeon's quests. The game does not say where you are in there, so they are not sorted by distance.
- The full list is on the map. Your tracked quests are left as they are. Whatever else the game's list shows, such as a tracked recipe, is hidden with it.
- Enemies a quest needs are marked on their nameplates, with your count (3/8) beside the mark.
- Every enemy's nameplate tells how far off it is, on the other side from the quest mark: a melee picture within 5 yards, then the yards (10, 15, 20 ... 40+) with a picture of your class's attack that reaches that far. The number is the farthest it can be: 30 is more than 25 and no more than 30. White is close in, yellow ranged, orange the farthest, and a red number means nothing is sure to reach. Charging, throwing and shooting show only past 10 yards, as they cannot be done from closer than 8. The pictures are the game's own, and it goes by class alone, not by what your character has learned. To show a different picture for an attack, open the Context tab of Standard's window, press the attack, then the picture:

| Class | Past melee, up to (yards) |
| --- | --- |
| Warrior | charge 25, throw 30 |
| Rogue | throw 30 |
| Paladin | judgement 10 |
| Hunter | shoot 35, snipe 45 |
| Mage | instant 20, bolt or wand 30, nuke 35 |
| Shaman, warlock, priest, druid | instant 20, bolt or wand 30 |

### Standard Auction

Included. To keep the auction window as the game has it, turn Standard Auction off in the game's AddOns list. It adds three tabs beside the game's own, all worked by controller or mouse.

- **Upgrades:** your gear laid out as on the character window, and beside each slot what is on sale that beats it, with what would change in green and red. Require the attributes you want, sort by price or level, and press twice to buy.
- **Professions:** your recipes, what each material is worth and what you are short, a press to buy it, and the profit or loss on what you make. Also a table of the recipes on sale for your profession. Open each profession's window once, so that its recipes can be listed.
- **Bags:** what you carry, what it is on sale for, what a vendor pays and what auctioning it would gain you. Press an item to set the price, quantity and duration and create the auction, or to hand it to the game's Sell tab.

## Installation

### Windows

1. Download [Standard.zip](https://github.com/boydbuchanan/Standard/releases/latest/download/Standard.zip) from the [latest release](https://github.com/boydbuchanan/Standard/releases/latest).
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns`. You should have `Standard`, `StandardAuction`, `StandardBags` and `StandardContext` folders there.
3. Restart the game.

### Steam Machine, Steam Deck and Linux

In Desktop Mode, open a terminal (Konsole) and run:

```bash
curl -L https://github.com/boydbuchanan/Standard/releases/latest/download/Standard-linux.tar.gz | tar -xz
bash install-standard.sh
```

The script searches your home folder and mounted drives for the game, asks which one if it finds several, and installs the addons.

To update, run `update-standard.sh`, kept in the same folder. If you download [Standard-linux.tar.gz](https://github.com/boydbuchanan/Standard/releases/latest/download/Standard-linux.tar.gz) in a browser and extract it, both scripts can be run by clicking them; choose **Run in Konsole** to see what they do.

| To                             | Run                                             |
|--------------------------------|-------------------------------------------------|
| Say where the game is          | `bash install-standard.sh "/path/to/_forever_"` |
| Install from a zip you have    | `bash install-standard.sh Standard.zip`         |

If the controller acts like a mouse and keyboard, set the game's controller layout in Steam to a gamepad layout.

## Before you install

On first login Standard sets its own key bindings, controller settings and screen layout.

- It turns on the interact key, target of target, Auto Attack/Auto Shot and Attack on Assist, and keeps them on.
- `/std keys undo` puts your old keys and controller settings back.
- Your own Edit Mode layouts are kept. Pick one in Edit Mode to go back to it.
- Standard is made to run with the game's own controller interface turned off.
- The game does not let keys change during combat, so in a fight the D-pad is always your action bar.

## Controls

| Controller     | Keyboard  | Mouse   | Does                                       |
|----------------|-----------|---------|--------------------------------------------|
| D-pad          | 1 to 4    |         | Abilities: left, up, right, down           |
| X              | 5         |         | Interact or attack                         |
| Y              | 6         |         | Inspect                                    |
| B              | 7, Esc    |         | Cancel                                     |
| A              | 8, Space  |         | Jump                                       |
| Left shoulder  | 9         | Back    | Target a friend; in a group, you then your party |
| Right shoulder | 0         | Forward | Target an enemy                            |
| Left trigger   | Shift     |         | Second action bar                          |
| Right trigger  | Alt       |         | Third action bar                           |
| Both triggers  | Shift+Alt |         | Fourth action bar                          |
| Left stick in  |           |         | Run on                                     |

With a trigger held, the shoulders are class actions.

| Held          | Select ( - )      | Start ( = ) |
|---------------|-------------------|-------------|
| Nothing       | Bags              | Menu grid   |
| Left trigger  | Map and quest log | Consumables |
| Right trigger | Professions       | Spellbook   |
| Both triggers | Talents           | Character   |

## Commands

| Command          | Does                                                       |
|------------------|------------------------------------------------------------|
| `/std`           | Shows your current settings and the commands               |
| `/std actions`   | Opens the Standard window (also on the minimap button)     |
| `/std size 110`  | Sets the interface size, from 80 to 150                    |
| `/std layout`    | Puts Standard's screen layout back as it was               |
| `/std move`      | Moves actions around your bars                             |
| `/std keys undo` | Restores your old keys and controller settings             |
| `/std bars off`  | Turns Standard's bar changes off (`on` brings them back)   |

## Releasing

Pushing a version tag (for example `v0.47`) builds the release: `Standard.zip` and `Standard-linux.tar.gz`, which holds the two Linux scripts. The tests are in `tools/`.

---

<sub>World of Warcraft is a trademark of Blizzard Entertainment. Standard is a fan-made addon and is not affiliated with or endorsed by Blizzard Entertainment.</sub>
