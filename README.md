# TheHunt

Hunt supported Dragon's Gate monsters with class-based recovery, looting, group support, and optional walking.

**[Drake setup and full command guide](DRAKE.md)** covers installation, claw combat, Dragon Vigor and a first hunt. The package provides its own `wset` alias.

## Requirements

- Mudlet 5 or newer with GMCP enabled. Log in and wait for Mudlet to receive your character and vitals.
- Start where you can safely fight targets recognized by the package. Choose an attack style with `wset`, or use `wset auto` to follow weapon readiness.
- For gear replacement, carry an intact spare in inventory or in an accessible backpack. The script checks for a matching piece first in each location. Fallbacks include leather mail, a light soft leather breastplate, or a light bearskin pelt for body armor, and a light leather buckler for shields. Leave enough space to retrieve the spare.
- To cast, prepare the spells and carry the required runes. Spell choices depend on your character's Spellcasting skill, prepared spells, and available rune charges.

## Install or upgrade in Mudlet

Paste this line into the command bar of your Dragon's Gate profile. If your older copy asks you to stop before updating, stop it, apply the upgrade, then start it again.

```lua
lua installPackage("https://github.com/wizzydizzy-ctrl/dragons-gate-thehunt/releases/latest/download/TheHuntInstaller.mpackage")
```

The same line installs TheHunt on a fresh profile, upgrades the older local alias package, or checks an existing GitHub install for updates. It saves a profile backup before replacing an older copy. Once installed, use `thehunt status` to see the version.

## Starting settings

New profiles start with walking, exit scouting, confirmed group combat, coin and item pickup, stripping, healing to above 85%, and self-Vigor enabled. Use `thehunt walk off` before starting if you want to stay in one place during ordinary hunting. Walking off stops patrols, scouting, chases, returns and monster-count retreats. Emergency escape at 50 HP or less stays active. TheHunt saves your walking preference along with the other profile switches.

With grouping on, TheHunt checks `show follow` once if it sees a player and has no group information. Check your leader or followers with `thehunt status`. Another player can share your recovery room without authorizing combat or looting around strangers.

Room sharing, bag breaking and automatic monster-limit retreats start off. The scouting limit starts at three. The default target mode is both, the stance and Vigor slot are automatic, and weapon rotation runs in the Practice Yard. Turn Undead is available only to clerics. An unarmed first-stage Dragon defaults to spells. Existing saved choices take precedence.

## Commands

After the script name, use a unique prefix of at least three letters or a singular or plural form. For example, try `thehunt walk`, `thehunt item on`, or `thehunt loo coi off`. Ambiguous prefixes list the available choices.

Type `thehunt` to start or stop. Use `thehunt status` to check the session. Explicit `start` and `stop` commands also work.

TheHunt saves the style you select with `wset` or `thehunt wset` and restores it at login for the current race, class, and subclass or dragon stage. Temporary weapon rotation and equipment fallbacks leave the saved choice alone. Use `thehunt wset status` to see the saved choice and the current attack style. If you have a Mudlet login trigger that sets `wset` to a fixed style, remove that command so the saved choice can carry over.

```text
thehunt
thehunt start
thehunt stop
thehunt status
thehunt stats
thehunt debug
thehunt help
thehunt check
thehunt update
thehunt rollback
```

## Optional backpack storage

Backpack storage starts **off** and is saved separately for each character. Run `dgcore update` first and wait for completion. Use Core 0.1.8 and Item Tools 1.1.44 or newer. Open and carry every backpack. Keep item pickup on and bag breaking off.

```text
thehunt items on
thehunt breakbags off
thehunt backpack on
thehunt start
```

TheHunt checks inventory and looks in each open carried backpack before packing. It uses ordinary loot bags first, then tries spare backpack space for eligible hunt pickups and loot containers. It tries another open backpack if a deposit fails for size or weight. It leaves items that do not fit in inventory. Starting gear, duplicate descriptions and unconfirmed deposits are excluded from the sale record. Backpacks with the same name are checked together.

`thehunt backpack` toggles storage. When stopped, enabling it schedules a scan for the next start. While hunting, enabling it starts the scan at the next safe opportunity. `thehunt status` shows the number checked, such as `5/5 checked`. Gear already carried, equipped or in a backpack stays protected from automatic swaps and SellHunt. A partial scan blocks SellHunt. Open and carry every backpack, then restart with storage on to retry.

`thehunt backpack off` stops new deposits. Confirmed deposits survive stops, restarts and disabling storage. The record stays in your local profile.

At the shop, stop hunting and use `sellhunt preview` to check what can be retrieved. Use `sellhunt start` to sell. Only recorded backpack deposits are eligible for withdrawal. Keep personal items out of loot containers and avoid swapping identical items between sessions. The game identifies them by description.

## Choosing your Vigor slot

Run `info runespells` and find the number before your prepared Vigor spell. If Dragon Vigor is in slot 2, use `thehunt vigor 2` or `thehunt vig 2`. The number turns self Vigor on and is saved separately for each character. TheHunt verifies the spell, eligibility, runes, fatigue and weapon readiness before casting. If the slot changes, set the new number or return to automatic selection.

- `thehunt vigor status` shows the current choice. The status box also shows Self Vigor and Vigor slot.
- `thehunt vigor` toggles self casts. `thehunt vigor off` and `thehunt vigor on` keep your slot.
- `thehunt vigor auto` enables automatic selection and clears the number. This is the default.

This setting affects your own runic Vigor. It leaves attack spells, group support, prayer and psychic recovery unchanged.

## Checking a hunt

- `thehunt status` shows settings and current activity. The short form `thehunt stat` still works. During a hunt with item pickup enabled, **Loot slots used** shows the equipped and carried count after an inventory check. At 23/24 you can pick up one more item. At 24/24 TheHunt makes space before grabbing another item, keeping slot 25 free for swapping gear.
- To refresh the count during a hunt, type `inv` and wait for the inventory total. A carried bag uses one slot. Putting an item or a smaller bag inside frees one slot. Coins and items already inside a container use no additional slots.
- If the game reports no inventory room for a pickup, TheHunt checks inventory and looks again. When space is available, it retries the item once. A second refusal skips that item in the current room so other pickups can continue. A bag rejecting a deposit only affects packing.
- `thehunt debug` shows the target, last command, what the script is waiting for, time remaining when known, pending loot, and the most recent recovery attempt.
- If an inventory report is incomplete, TheHunt retries the loot check once. A second failure pauses item pickup and packing for this hunt. Combat, stripping and coin pickup keep their own settings. Check `inventory` and use `thehunt items on` to retry. When you only have equipped gear, TheHunt accepts the report without an `Items carried` heading if every item has a worn slot and the game shows the coin summary and total weight. A carried-only report works when both weapon and shield are unready and the listed weights add up to the total.
- `thehunt stats` shows the latest session, including after stopping. Starting a new hunt resets the totals. Kills count deaths seen in the room, so a teammate's kill can count. HP regained includes natural recovery. Skill uses come from decreases in the HUD's remaining uses at the same skill level.

Estimated profit per hour uses the change in your coin balance plus the estimated resale value of retained pickups, divided by elapsed hours. If no balance is available, the estimate uses collected coins. Known items use half the catalog price. Unpriced items are counted separately. Actual sale prices and haggling can change the result.

## What it does

- Checks fresh HUD rank information before the first short-range attack. When the target's position is known, it can advance or retreat before swinging. Stale information is ignored.
- Waits for confirmation before repeating sit or stand. A rejected cast can release the estimated wait early while any remaining game delay still applies. If the game rejects an attack style, TheHunt can switch to a usable attack for the hunt.
- Accounts for the fatigue needed for Vigor before turning, clawing or casting an attack spell. When a Heart Cleric is too tired for Lay Hands, TheHunt waits for enough fatigue or uses available recovery before trying again.
- With stripping and pickup enabled, secures drops during combat and saves routine packing for after the fight. At 24 occupied slots it can pack sooner to keep one slot free. Confirmed pickups and transfers update the inventory count so the script can skip redundant checks.

- Identifies supported monsters from room descriptions, targets them, and attacks with your selected style. Clerics can turn undead before attacking when they have at least 6 fatigue. Recovery depends on race, class, and available spells.
- First-stage dragons use prepared attack spells when unarmed in automatic mode. Weapon mode also falls back to spells when the weapon is removed. TheHunt waits if it cannot find a usable spell. Ready a weapon to return to weapon attacks, or choose a different attack style with `wset`.
- Ranks eligible attack spells by estimated damage per second. For equal DPS, it picks the spell with the lower fatigue cost. Touch spells require the same tactical rank, and each required rune needs at least 10 weaves.
- Controls corpse stripping and pickups separately. Use `thehunt loot off` followed by `thehunt strip on` to strip corpses and leave all drops on the ground. `thehunt loot on` enables all three switches. Uses item-specific pickup keywords and skips recognized food and drinks. Waits for the pickup or refusal before sending the next loot command. Known loot is picked up in descending base-cost order after coins. It counts equipped and carried items and keeps one of the 25 slots free. At the reserve it drops cheaper eligible items only for a higher-value pickup, making enough space before sending the pickup. It protects equipped gear, backpacks, container contents, spare armor and shields, and items with unknown values. Pickup words that succeed are shared with the other item commands in the same Mudlet profile. In both solo and group hunts, TheHunt collects eligible floor loot before attacking the next monster. Routine packing can wait until the fighting ends.
- After a rank mismatch, it can use a fresh DGHUD tactical report when all mobs with the target's description are in the same rank. It checks the room and target count before reusing the report. A stumble during retreat triggers a fresh tactical check.
- With walking on, when a mob flees, TheHunt finishes enabled stripping and loot pickup, then checks the room ahead before chasing, even if other monsters remain behind or exit scouting is off. It drops the chase if it sees another player or cannot confirm the room is clear of players. If the server returns a missing-target message while taking the exit, it refreshes both room views and tries once more if the mob is still visible. After entering a room with multiple eligible targets, it fights the closest to death first, favoring the pursued mob on a tie. It clears and loots the new room before scouting back toward any monsters it left behind.
- Stands after a trip or knockdown once roundtime clears, including in a room where the fight has already ended.
- At 50 HP or less, Heart Clerics sit and use Lay Hands in the current room until HP is above 80%, then stand and resume. Other characters finish enabled corpse stripping and loot pickup, then stop in the first room without living mobs and heal above 85%. Other players and corpses can be present. If an eligible target interrupts treatment once HP is above both 50 points and 50%, they fight there and finish recovery after combat.
- After clearing and looting a room, sits and heals until HP is above 85%. Heart Clerics use Lay Hands. Other characters use First Aid (`treat`). The same choice applies after an emergency retreat and when healing alongside the group. If a hostile mob interrupts routine healing, it fights above 50% HP or looks for a clear room at 50% or less. Toggle routine healing with `thehunt healup` or set it explicitly with `thehunt healup on|off`.
- In a clear room, heals alongside a resting leader or follower at any health below full. Stands when healed or when the group gets up, then waits to move until group members are standing.
- Stows broken armor, mail, shields, bucklers, and similar protective gear in an accessible backpack, then equips an intact spare from your inventory or backpack. It verifies the equipped item before resuming and gives urgent healing priority.
- Can walk through normal exits, avoid immediately doubling back, and follow a fleeing target when appropriate. It skips exits that return to the same room. Walking starts on for new profiles. `cemhunt start` limits the hunt to the Old Cemetery.
- When auto-walking enters Oak Woods, Woodland Clearing, or Large Grassland Clearing, it uses the loaded Mudlet map to stay there and favors the least recently visited rooms. If it leaves, it looks for a mapped route back. `thehunt area oak` enables this patrol from outside the area, `thehunt area any` allows all areas for the session, and `thehunt area auto` restores automatic detection.
- Starting inside Ork Lair automatically patrols rooms 7953–7963, including the Ork-hai Chambers and Whispering Cave. The open inner stone door connects the chambers to Nokka’s room. The patrol hunts Ork-ra, chieftains, and other supported hostile mobs, and keeps automatic walking and chases within the lair. Use `thehunt area lair` to select it explicitly.
- With item pickup on and bag breaking off, TheHunt packs ordinary loot in soft bags first. It recognizes the multicolored patched cotton carry-all as a container. It skips equipped gear and safety deposit boxes. Personal backpack space requires `thehunt backpack on`.
- If a put fails, TheHunt checks the contents again if they have changed since the last look. For an oversized item or a loaded bag, it favors a suitable box, chest or coffer. It uses known fits, size, reported weight and contents to choose where to try next. It can open a spare, skips locks and avoids containers holding a barrel of water. Only the game's reply confirms a fit.
- The two-handed longspear goes to a chest or coffer first. A large enchanting bearskin pouch can also hold it. TheHunt skips the crafted hemp sack and scuffed steelwood box for that spear, but can still use them for smaller loot.
- Full bags move intact. A later baggy sack no longer hides earlier bags from the packing routine. Identical bags and uncertain positions are skipped. After a weight refusal, TheHunt skips items of the same weight or heavier for that container until the next inventory scan. It still tries lighter items and other containers. A size refusal skips only that pairing. A full container stops receiving loot. Above 20 occupied slots, including equipped gear, TheHunt can also nest partially filled bags, fullest first. Hard containers stay out of smaller loot bags. With backpack storage enabled, the game decides whether a backpack can hold one.
- If nothing fits, TheHunt keeps the loot in inventory and continues hunting. A new container gives it another chance to pack. An unanswered contents check skips that container. An unanswered put for a nested bag triggers an inventory check.
- `thehunt breakbags` toggles whether the regular loot routine can break and discard suitable containers after removing coins. It starts off. Use `thehunt breakbags on` or `thehunt breakbags off` to set it explicitly. Enabling it disables automatic packing.
- In Oak Woods, Woodland Clearing, and Large Grassland Clearing, TheHunt prioritizes orks and skips eagles and shades for combat, chases, scouting, monster limits, and corpse stripping. It also skips stripping rabbit corpses in these rooms.
- With `thehunt scout on`, auto-walk looks in each direction and picks the room with the most eligible targets within your saved `thehunt monlimit` number. It uses that number for scouting even when automatic monster-limit retreats are off. Ties in the Oak Woods area favor rooms with orks. When there is no good fight, it keeps walking through readable, player-free rooms in the hunting area. It avoids doubling back when possible, prefers clear rooms, favors rooms outside the last six visits, and uses visible exit count to break ties. If it takes a route through a room that fails the monster rules, it passes through without starting a fight. If every exit is occupied, unreadable, or out of the hunting area, it waits and scouts again. Use `thehunt scout off` to go back to normal walking.
- From 8:00 PM until 6:00 AM game time, characters without night vision switch to normal walking and skip chases. At 6:00 AM, scouting resumes if `thehunt scout` was enabled. Dragons, Leuians, and Hithuals can keep scouting overnight. TheHunt reads the time shown on DGHUD's game clock when available and uses the game's nightfall and daybreak announcements otherwise.
- At startup, Monitanian Fighters practicing with a weapon check game time. In daylight, they stow a readied light in their backpack and wear a usable shield from carried inventory or the backpack. The swap waits for each equipment confirmation. In dark rooms, AutoLight can put the light back on when needed.
- Respects other players in the room through its group and sharing settings. It can pause combat around other players and pass through when walking is enabled. It tracks players passing through and refreshes the room when a player from the last room listing leaves. It skips monsters it sees running in from another room, so it can continue past a fleeing mob or fight a target already there.
- After a missed reply, checks the room, inventory or posture and retries safe actions once. If the retry fails, the hunt stops and explains why. It stops immediately on an unconfirmed drop, break or discard. Check `thehunt debug` before restarting.
- A grouped Heart Cleric checks sooner when a teammate joins or takes a heavy hit. Checks are spaced out when the group is stable, and a check still runs when the fight ends.
- Fighters defend when monsters advance on or attack a confirmed groupmate. If several need help, TheHunt uses known HP or a brief diagnosis to prioritize the weakest.
- `thehunt monlimit on` enables a monster-count limit in any hunting area. Set the maximum with `thehunt monlimit 3`, for example. With that setting, four or more living monsters trigger enabled corpse stripping and loot pickup, then a retreat to a clear room to heal above 85% HP. Corpses, collared pets, and Mercenary instructors are excluded from the count. The count and toggle are saved by race and class. The toggle starts off, with a saved default count of three.
- `thehunt crowd` toggles group retreat. It defaults to **off**. Use `thehunt crowd on` to back out at **five or more living monsters** when leading a confirmed group without a healer. Four or fewer allow combat. The rule also caps scouting at four in that situation if your scouting limit is higher. `thehunt crowd off` cancels a pending group retreat and leaves group combat enabled. The setting is saved with your hunting profile.
- When enabled, `thehunt monlimit` takes precedence over `crowd`. Scouting still uses your saved monster count. Both switches leave low-health recovery in place.
- While following a group leader, TheHunt keeps fighting in crowded rooms. Your low-HP retreat threshold still applies.
- TheHunt starts fatigue recovery below 20 fatigue in a clear room, after looting, or below 5 fatigue in combat. Clerics, RuneMages, Dragons, Bards, and Foresters use an eligible prepared Vigor spell when they can cast. Psions and Psycians use `psi vigor` when Vigor Self appears in `info psion` and they have PSI. These characters can rest in a clear room when they cannot cast. Fighters and other non-casters use Strengthen, which requires deity favor.
- Heart Clerics start fatigue recovery below 20 in combat too. They use Vigor Touch when prepared, even with only one weave left, provided they can pay its fatigue cost. Urgent Lay Hands recovery takes priority.
- Claw attacks require at least 5 fatigue, leaving a point in reserve after a four-point double claw. Below 5, TheHunt uses the character's fatigue recovery method before clawing.
- In clear rooms, TheHunt waits until fatigue reaches 20 before automatic movement. Characters with a lower maximum recover to that maximum.
- Dragons try Vigor at 20 fatigue or less in combat and wait for its pulses before recasting. A double claw needs enough for the attack, a new weave and one extra point, normally 8 fatigue. If casting is blocked, check `thehunt debug` for fatigue, slot and rune information. Colored and winged Dragons can refresh their stage with `info`. In a clear room, recovery starts below 20 fatigue.
- Dragon Dart waits for the previous projectile to finish before casting again. A missing reply times out so the hunt can recover.
- In the Beast's Nest, TheHunt recognizes snarling beast deaths and skips corpses another player already stripped, even when they stay in the room.
- In Oak Woods, Woodland Clearing, and Large Grassland Clearing, item looting keeps containers stripped from corpses. With coin pickup enabled, it opens each container and takes its coins, with a second coin pickup only when the first one was gold. It fills containers before nesting them unless inventory space is low. After a confirmed pickup, it updates its list of containers still on the ground and uses that list for the next pickup. It remembers items the game says are fixed in place if you revisit that room during the hunt. These steps leave the carried backpack alone.
- Locked containers stay intact in carried inventory for the locksmith. TheHunt skips them and keeps hunting.
- In Crystal Cavern, TheHunt targets turquoise, amethyst and matron crystalline spiders and the wide-eyed crazed miner. Bats and other creatures are excluded from targeting, scouting scores, monster counts, pursuit and stripping. With stripping enabled, TheHunt refreshes the room after a kill and inspects numbered bodies. It strips only a matching dead spider or miner with a listed item, including visible equipment. Empty bodies can remain visible. When another player strips a body, TheHunt refreshes the room and checks which numbered corpses still have loot. It also verifies bodies outside the cavern when hunting with a confirmed group.
- When monsters remain in Crystal Cavern, TheHunt may queue one pickup during a confirmed strip delay. It waits for a reply before collecting more, gives loose valuables priority over packing, and refreshes contested loot without rejecting a valid pickup word.
- South from 10656 is reserved for a fleeing target. TheHunt first checks that the target is visible and no other player is south. After the chase and enabled pickups it returns north from 10655, even if 10656 was empty. Ordinary scouting, walking and escapes exclude that south exit.
- Crystal Cavern follows the same packing rules. Chests, coffers and boxes can hold smaller bags when open. They never go inside pouches.
- TheHunt stops when the game returns to the character menu. Start it again after logging into the character you want to hunt with.
- Tinkerers can drop a delicately crafted gold music box. With items enabled, TheHunt uses `get music` and packs the closed box as loot when there is space.
- In Spiraling Tunnel, TheHunt stands and looks again after slipping on a walk. It keeps the exit available. During a chase, it checks the destination again before retrying.
- In the tunnel, a fresh HUD rank takes priority. When one monster wanders in with a reported direction, TheHunt can use that direction for up to five seconds. An advance toward you cancels that move.
- After two opening swings fail because a lone silver golem is out of reach, TheHunt checks `tac` before the next uncertain opener. It skips the extra check after finding a golem in your rank. A new hunt resets this behavior.
- When a golem whirs to a stop, TheHunt checks for a corpse. With stripping and coin pickup enabled, it can queue one `get coin` during the strip delay after a silver golem or gnomish tinkerer drops coins and turns to dust. It waits for the pickup result before collecting more or moving on.
- In the Oak Woods area, TheHunt recognizes the rogue's final-curse death message. With stripping and item pickup enabled, it packs the rogue's looted dagger in the sack from the same corpse. It checks the inventory for the exact carried dagger and numbers the command when another dagger is equipped or carried.

Common switches include `thehunt turn`, `thehunt walking`, `thehunt monlimit`, `thehunt group`, `thehunt crowd`, `thehunt share`, `thehunt loot coins`, `thehunt loot items`, and `thehunt strip`. Run a switch by itself to toggle it or add `on` or `off`. Use `thehunt targets undead|living|both` to set which targets to engage.

Set your hunting stance with `thehunt stance frenzied`, `thehunt stance aggressive`, `thehunt stance normal`, `thehunt stance careful`, or `thehunt stance defensive`. Short forms such as `fren`, `agg`, `norm`, `care`, and `def` work too. The setting applies to eligible characters in both solo and group hunts and is saved by race and class. `thehunt stance auto` uses your current stance solo and switches to Frenzied in a confirmed group. `thehunt status` shows your saved hunting stance, current stance, and eligibility.

## What it does not do

- It does not target collared pets or deliberately select a target whose keyword could also select a pet. With DGCore installed, it uses the full shared monster name list. Area rules, your target filter and room safety checks still apply. Standalone installs use a smaller starter list. Mercenary instructors are ignored in the Practice Yard.
- It does not open doors or use special passages for random walking.
- It does not cast with a readied weapon. Turn Undead is available to Clerics.

Stay present and able to respond while the script runs. See the [Dragon's Gate Rules of Conduct](https://dragons-gate.com/legal/rules/).

Known failed words are skipped in later sessions. Capacity, weight, and merchant refusals leave the word lists alone.

## Update

`check` reports the installed and available versions. Run `update` while the script is running or stopped. The script continues while Mudlet verifies the download, pauses while Mudlet installs it, and resumes if it was still running when the swap began. If installation fails, Mudlet attempts to restore the previous verified release and resume it. Stop the script before running `rollback` to switch to the previous saved release. Updates are manual.

Use `dgcore update` to refresh all installed packages and the shared monster and item lists. `thehunt status` shows the monster catalog source. `thehunt debug` can show a missing name. TheHunt reads shared loot keywords and base costs in silver from DGCore. Without Core it falls back to Item Tools or its own bundled data.

If you installed only TheHunt and want the full lists, add Core once, then run `dgcore update`.

```lua
lua installPackage("https://github.com/wizzydizzy-ctrl/dragons-gate-core/releases/latest/download/DragonGateCoreInstaller.mpackage")
```

## Mercenary Yard weapon practice

With walking on, TheHunt patrols the ten Yard rooms in a loop and tries another visible direction if an exit is blocked. It waits for attack and rank-movement replies and respects the game's combat delay.

Use `wset weapon` to practice with a short iron rapier for Piercing Weapons, a short iron mace for Blunt Weapons, and a short iron dagger or sword for Sharp Weapons. Keep the spares in a carried backpack or your inventory. TheHunt chooses the lowest rank that still has uses remaining. Ties go to piercing, blunt, then sharp. It puts the previous weapon in your backpack, retrieves and readies the next one, then resumes combat. It uses DGHUD Skills data when available and sends `focus off` in the Yard when Focus Force reaches zero.

Once all three weapon skills are ready to train, rotation checks your skill report for Biting, Clawing, Breath Weapon, and Stinging, in that order. It practices skills you have with uses remaining. Biting can keep the weapon readied. For Clawing, TheHunt puts the weapon in your backpack and removes a readied shield during daylight so you can double claw. It leaves a readied light source alone. Breath Weapon uses `breathe`, and Stinging uses `sting`. [Dragon’s Gate combat commands](https://www.dragons-gate.com/commands/combat/)

Weapon rotation starts automatically in the Practice Yard. Use `thehunt rotate on` to enable it across hunting areas, or `thehunt rotate off` to disable it. Typing `thehunt rotate` flips the setting. The setting is saved by race and class and shown in `thehunt status`.

With [Dragon’s Gate Core](https://github.com/wizzydizzy-ctrl/dragons-gate-core) installed, `dgcore status` includes this package and `dgcore update` updates it along with the other installed automations.

## Build from source

```bash
python3 build.py TheHunt 0.1.0 --output dist
python3 tests/run.py dist/TheHunt.mpackage
```

The tests require Lua on your path and run against a simulated Mudlet profile. Set `LUA` to choose another Lua executable.

Attach both `.mpackage` files and `manifest.json` to the GitHub Release with tag `v0.1.0`.
