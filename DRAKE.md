# TheHunt for a Drake

This setup uses claws for combat, Dragon Vigor in **slot 2** for fatigue, and First Aid for health. Start with one easy opponent. Stay at the keyboard and type `thehunt stop` whenever you want control back.

## 1. Install in Mudlet

In Mudlet 5 or newer, enable GMCP in your Dragon's Gate profile. Paste this single line into the **game command bar**.

```lua
lua installPackage("https://github.com/wizzydizzy-ctrl/dragons-gate-thehunt/releases/latest/download/TheHuntInstaller.mpackage")
```

Wait for the install message. Already have the suite? Run `dgcore update` to get the shared monster names, item keywords and prices. The standalone package uses a starter list and updates with `thehunt update`. TheHunt includes its own `wset` alias and manages the attack flags. You can use a fresh profile without adding variables, aliases, triggers, or a HUD. If you already use a custom `wset` alias, use `thehunt wset claws` to address this package directly. Check for login triggers that change your style.

## 2. Check your Drake and your spell

Log in, wait for your character and vitals to load, and enter each command separately. Let each report finish.

| Game command | What to check |
| --- | --- |
| `info` | Your character is a Drake, a second-stage Dragon. |
| `skill` | Spellcasting is at least level 2 for Dragon Vigor. First Aid lets you treat wounds. |
| `info runespells` | Find **Dragon vigor**. The first number on its row is your prepared slot. |
| `info magick` | Both Dragon and Vigor need at least 10 weaves remaining for this setup. |
| `inventory` | Unready your weapon so you can cast. A shield can stay on. Leave both hands free for double claw. |

For example, if you see this line, use **2**. The 59 on the right counts past casts.

```text
2          Dragon vigor         (vigor   )[N] 59
```

If the spell is missing and you know it, prepare it with `weave dragon vigor aura`, then run `info runespells` again. Setting a slot only tells TheHunt which prepared spell to use.

## 3. Set up a first hunt

Enter these commands in order while stopped. This suggested setup leaves item pickup off and enables corpse stripping and coin collection. It sets the monster limit to one for when you enable walking.

```text
wset claws
thehunt vigor 2
thehunt rotate off
thehunt targets both
thehunt group off
thehunt healup on
thehunt loot off
thehunt strip on
thehunt coins on
thehunt monlimit 1
thehunt monlimit on
thehunt scout off
thehunt walk off
thehunt status
```

Check for **2nd stage Dragon**, **claws**, **no weapon ready**, **Self Vigor ON**, and **Vigor slot 2 (dragon vigor)**. If the slot is unverified, run `info runespells` and then `thehunt vigor status`. If Dragon Vigor has a different number, use that number or `thehunt vigor auto`.

In a room with one manageable monster, enter this command.

```text
thehunt start
```

TheHunt looks around, chooses a supported target and closes the distance if needed. Against an ork you should see `claw ork`. You can check `thehunt status` without interrupting combat. Use `thehunt stop` to end the hunt.

**Movement matters.** New profiles have walking, scouting and group combat on. The setup above turns all three off for the first hunt. With walking off, TheHunt stays put except for emergency recovery. At 50 HP or less it stops in the first room without living mobs, even if another player is there. Chasing, returning and monster-count retreats require walking on. Once you're comfortable, use `thehunt scout on` and then `thehunt walk on` during a hunt.

## 4. How recovery works

- **During combat** a Drake tries Dragon Vigor at **20 fatigue or less**. With slot 2 selected, a character named Arin would send `invoke 2 at Arin`. TheHunt fills in your name. It needs enough fatigue for the cast plus one spare, normally 4 points. It waits for Vigor pulses before recasting.
- **Below 8 fatigue** claws normally wait for recovery. This leaves 4 for double claw, 3 for the next weave and 1 spare. Use `thehunt debug` to check the slot, fatigue and runes. If the stage is missing, type `info` and recheck `thehunt status`. If Vigor is unavailable, watch your fatigue and use `thehunt stop` if you need to intervene.
- **After the fight** TheHunt finishes enabled looting. In a clear room it recovers below 20 fatigue and waits for 20 or your lower maximum before walking. It can rest if it cannot cast. With `healup` on, it sits and treats to above 85% HP, then stands.
- **At 50 HP or less** the Drake tries to finish enabled looting, find a clear room and recover. This is 50 hit points. If a monster interrupts recovery, it can fight again above 50% health and finish treating afterward. Disabling routine healing leaves emergency recovery active.

## Command reference

Switches accept `on` or `off`. A bare switch flips its current setting. Use unique abbreviations of three or more letters, such as `thehunt vig 2`, `thehunt walk`, or `thehunt item off`. Singular and plural forms work. Use explicit settings in a saved setup so repeating it has the same result.

### Vigor for your character

| Command | Effect |
| --- | --- |
| `thehunt vigor 2` | Enables self Vigor and selects prepared slot 2. Substitute your own number. |
| `thehunt vigor auto` | Clears the selected number, enables Vigor and lets TheHunt choose an eligible prepared spell. This is the default. |
| `thehunt vigor` | Toggles automatic self casts and remembers your slot. |
| `thehunt vigor off` / `thehunt vigor on` | Pauses or resumes self casts while keeping the selection. |
| `thehunt vigor status` | Shows the current character's setting and the known spell in the selected slot. |

Your Vigor setting is saved by character name. Two Drakes can use different numbers in the same profile. A selected slot must contain a recognized, eligible Vigor spell. If the spell moves, the script skips that cast. Check `info runespells` and choose the new number or use `auto`. The setting only affects your own runic Vigor. Attack spells, healing, group support, prayers and psychic abilities keep their existing rules.

### Attack style

Use either `wset` or `thehunt wset` before the style. TheHunt saves your choice by race, class and subclass or Dragon stage. Choosing a style does not equip gear.

| Command | Effect |
| --- | --- |
| `wset status` | Shows the selected style, weapon readiness and effective attack. |
| `wset claws` | Uses `claw`. Recommended for this Drake. |
| `wset bite` | Uses `bite` if your character can bite. A readied weapon still blocks Vigor. |
| `wset auto` | Follows weapon readiness. An unarmed Drake uses claws. An unarmed first-stage Draco uses spells. |
| `wset weapon` | Uses `kill` with a readied weapon. `wset weapon pole` tells the script to allow polearm reach. |
| `wset brawl` / `wset ma` | Uses `punch` or `martial backhand at` respectively. |
| `wset missile` | Nocks a dart and fires. Bring the correct readied launcher and ammunition. |
| `wset spells` | Chooses an eligible attack spell by estimated damage per second, breaking ties by lower fatigue cost. With a readied weapon it uses `kill`. |
| `thehunt rotate` | Toggles practice weapon rotation for auto or weapon mode. It normally starts in the Mercenary Practice Yard only. It favors the lowest skill with uses left, then available natural attacks. Keep it off for claws only. |
| `thehunt stance auto` | Keeps the current solo stance and requests Frenzied in a confirmed group for eligible characters. |
| `thehunt stance frenzied` | Requests a fixed stance. Other choices are `normal`, `aggressive`, `careful` and `defensive`. Short forms like `fren` work. `thehunt stance` shows the selection. |

### Targets and travel

| Command | Effect |
| --- | --- |
| `thehunt targets both` | Includes living and undead targets. Use `living` or `undead` to restrict it. `thehunt targets` shows the current choice. |
| `thehunt turn` | Toggles Turn Undead for Clerics. A Drake attacks eligible undead normally. |
| `thehunt healup` | Toggles routine healing after combat. |
| `thehunt monlimit 3` | Sets the maximum number of living monsters. The default is three. Changing the number leaves the switch as it was. |
| `thehunt monlimit on` / `off` | Enables or disables automatic retreat above that number. At a limit of three, four triggers retreat. Following a leader suppresses this retreat. |
| `thehunt walking` / `thehunt walk` | Sets and saves automatic travel, including before starting. Ordinary walking avoids immediate backtracking where possible. |
| `thehunt scout` | Looks down exits before walking and favors player-free rooms with more eligible targets within the saved limit, even if retreat is off. Drakes can scout at night. |
| `thehunt area auto` | Detects supported patrols. Use after starting. `thehunt area` shows the current area. |
| `thehunt area oak` | Uses the loaded map to patrol Oak Woods, Woodland Clearing and Large Grassland Clearing. |
| `thehunt area lair` | Patrols Ork Lair rooms 7953–7963, including chieftains. |
| `thehunt area any` | Clears those area restrictions for the current hunt. |

TheHunt skips collared pets, ambiguous pet targets and Mercenary instructors. It ignores eagles and shades in the Oak Woods patrol. With walking on, when a target flees, it finishes enabled looting and checks the next room for players before pursuing. A chase may return to unfinished fights.

### Loot and equipment

| Command | Effect |
| --- | --- |
| `thehunt loot` | Switches stripping, coin pickup and item pickup together. `loot off` clears all three. |
| `thehunt strip` | Toggles corpse stripping independently. |
| `thehunt coins` / `thehunt loot coins` | Toggles coin collection. |
| `thehunt items` / `thehunt loot items` | Toggles pickup of eligible items and loot containers. |
| `thehunt breakbags` | Off by default. On permits breaking and discarding suitable emptied loot containers and disables automatic packing. |

Check `thehunt status` for **Loot slots used**. Five equipped items and no loose items count as 5/24. TheHunt can collect 19 more items before it needs to make space. The last inventory slot stays free for gear changes.

If the count looks high, type `inv`, wait for the total weight line, then type `thehunt status`. Five equipped items plus six carried items should show **11/24**. A bag takes one slot, regardless of how many things are inside it. Loose food and drinks count toward the limit even though TheHunt skips them on the ground.

**Before enabling items**, put valuables you want to keep in your backpack. Item pickup can pack loose carried items into loot containers and swap cheaper carried loot for more valuable finds to keep a slot free. It protects equipped gear and backpacks. With bag breaking off it can nest full containers in other containers. For equipment replacement, keep an intact spare shield or armor in inventory or an accessible backpack, with room to swap.

### Hunting with others

| Command | Effect |
| --- | --- |
| `thehunt group` | Toggles combat with confirmed groupmates. TheHunt requests `show follow` once if the roster is missing. You can also run it manually. TheHunt collects enabled drops between targets and waits for seated members before moving. |
| `thehunt crowd` / `thehunt crowd on` / `thehunt crowd off` | Toggle retreat at five or more living monsters when leading a group without a healer. Defaults to off. An enabled `monlimit` takes priority. |
| `thehunt healer Kiki` | Identifies a group healer whose title hides the class. Replace Kiki with their name. `thehunt healer off` clears it and `thehunt healer` shows it. |
| `thehunt share Kiki` | Allows one named player in your current room until you leave or stop. Use after starting. |
| `thehunt share on` / `off` | Allows anyone present or restores the normal player checks. Sharing resets off at the next fresh start. |
| `thehunt share status` | Shows any current sharing exception. |

With sharing and grouping off, TheHunt pauses around other players or walks past when walking is enabled. Use sharing only where you intend to hunt together.

### Session controls and maintenance

| Command | Effect |
| --- | --- |
| `thehunt` | Starts when stopped and stops when running. |
| `thehunt start` / `thehunt start all` | Starts hunting supported monsters. `cemhunt start` limits the hunt to the Old Cemetery. |
| `thehunt stop` | Stops the automation. The game may still finish commands already sent. |
| `thehunt status` / `thehunt stat` | Shows settings, version, current state and target. |
| `thehunt stats` | Shows the current or last session's kills seen, coins, estimated loot value, damage, recovery and available skill progress. A new start resets totals. |
| `thehunt debug` | Shows the last command, what TheHunt is waiting on and pending work. Check here first if it seems stuck. |
| `thehunt help` | Shows built-in command help. |
| `thehunt check` | Checks GitHub for a newer release. |
| `thehunt update` | Downloads and verifies the release. A running hunt pauses for the swap and normally resumes on the same character. |
| `thehunt rollback` | Restores the previously saved release when available. Stop the hunt first. |
