# Changelog

What changed in each SettlersGM release, newest first. Dates are when the
release was announced (the `version.txt` bump), not when work started.

Entries up to 1.2.0 are rebuilt from the git history. Those commit messages
are short, so the early notes are summaries, and the odd change may sit one
release out from where it really shipped.

## Unreleased

- **Fixed: a crash while knights were fighting.** Removing a road, or losing
  the land under it, sent away a knight who was in a duel on it. A second
  attacker could then take him on as well, and the game crashed drawing the
  fight after one of them had killed him. Knights in a duel now finish it, and
  an attacker whose opponent is gone or already dead gives up and goes home.
- **Sharing a crash save is easier.** After a crash report is sent, a new
  button opens the itch page, where the link to the save can be left in a
  comment.

## 1.2.9

- **Fixed: mines never dug the ground they stood on.** The tile under a mine,
  and the one under its flag, were skipped, so a geologist still found ore
  there after the mine ran dry. Both are now dug like the rest.
- **Fixed: stones a stonecutter could never reach.** He only cut a stone from
  the tile below and to the right of it, so a building there - often his own
  hut - put the stone out of reach for good. He now cuts from another side
  when that tile is built over or under water.
- **Fixed: workshops and mines that could stop with their stocks full.** The
  map could still show a serf at the door or flag after he had left, and a
  worker carrying goods out waited for him for ever. That stale entry is now
  cleared first, as 1.2.8 did for woodcutters and stonecutters.
- **Fixed: huts left without a worker after a road was removed.** Removing a
  road sent away everyone standing on it, even a woodcutter only crossing it
  on his way to a tree, and his hut never asked for another. Workers crossing
  a road now carry on. Woodcutters, stonecutters, foresters, fishers and farms
  that have already lost their worker, in older saves too, ask for a new one.

## 1.2.8

- **Fixed: serfs circling a warehouse and jamming the roads.** 1.2.7 made
  buildings turn away serfs they had not sent for, and warehouses got that
  check too. But most serfs walk into a warehouse unasked: lost serfs,
  transporters from a removed road, workers from a pulled-down building. They
  were refused, wandered off, found the same warehouse and were refused again.
  A warehouse now takes in all of its owner's serfs, as the original does.
- **Fixed: the strength graphs all showed the same line.** Territory,
  buildings and military strength all drew the overall score. Each graph now
  shows its own values.
- **Fixed: building counts of 10 or more.** The "+3 under construction" mark
  covered the second digit, so 33 guardhouses read as "3+3". It now sits after
  the whole number.
- **Fixed: the strong/weak knight setting was ignored in attacks.** A building
  sent out whichever knight came last in its list, not the one picked for the
  attack, so attackers looked random. It now sends the chosen knights, and
  picks the strongest (or weakest) across all the buildings taking part
  instead of emptying the nearest one first.
- **Fixed: the exchange button could put a weaker knight in place of a
  stronger one.** While an exchange was running, a knight coming home from a
  fight could walk into the gap meant for a stronger knight. During an
  exchange those knights now go to the castle.
- **Fixed: woodcutters and stonecutters that stopped working.** The map could
  still show a serf standing on a tile after he had left it, and a worker
  waiting for that tile to clear - at his door, his flag or a stone - waited
  for ever. Those waits now clear the stale entry first.
- **The knight bar arms waiting serfs.** When the bar calls for a knight, an
  idle serf already in a stock with a sword and shield is armed first. Before,
  only newborn serfs became knights, so serfs and weapons piled up side by
  side until you pressed the train buttons.
- **Swords and shields share a transport priority.** While they sit next to
  each other in the transport list (the default), neither goes first: the one
  you have fewer of in stock is carried. Move them apart in the list for the
  old strict order.
- **Mines reach further.** A mine now digs about four rings of ground around
  it instead of three, so you no longer need a second mine beside it to reach
  the rest of a deposit.
- **Computer opponents build working settlements.** They keep at most four
  building sites open at once instead of spreading their planks and stone over
  a dozen. They put flags along their roads, set the tool maker's priorities
  themselves, build the quarry straight after the sawmill, and add fishermen
  where there are fish.
- **Each opponent plays to their portrait.** How often they attack, whether
  they send their strongest or weakest knights, and which of your buildings
  they like to go for now depend on the character, using the original
  game's values for each portrait.
- **Campaign opponents attack.** They now attack and build towers on their
  front line in the missions too, not only in custom games. The missions are
  harder for it.

## 1.2.7

- **Fixed: a crash while the computer player was planning a road.** Where two
  neighbouring points of ground ended up five steps apart in height, the road
  search ran off the end of its slope table and the game stopped. Steeper
  ground now simply costs the most to cross.
- **Fixed: a digger could carry on after his building site was gone.** If the
  site burned or was pulled down, a digger the site had lost track of kept
  reshaping the ground, which is the likely way that five-step slope appeared.
  Every building now remembers which serf it sent for, and a digger stops as
  soon as his site is gone.
- **Fixed: garrisons miscounting the knights on their way.** A knight who got
  lost could be taken off a garrison's count twice, so it called for the wrong
  number of replacements.
- **Better crash reports.** They now check the map and the diggers at the
  moment of the crash, and keep the rare warnings instead of filling up with
  repeated ones. After sending a report you can also share the game it
  crashed in: upload the crash save to Google Drive or similar and paste the
  link. Nothing is uploaded unless you paste a link yourself.

## 1.2.6

- **The Options box shows what you can click.** The Screen, Messages, Invert
  and Sfx settings now sit on small wooden planks with yellow lettering, like
  the game's other buttons, instead of being green text that looked the same
  as the labels. Click a plank to change the setting. (Clicking the Sfx label
  itself no longer switches Mono/Stereo - only its plank does.)
- **Linux: fullscreen covers the whole screen.** It now uses real fullscreen,
  so the desktop's top bar no longer pushes the control panel off the bottom.

## 1.2.5

- **Fixed: a crash when a building under attack burned down.** The knight
  called out to defend it was waiting at the door when the building burned and
  disappeared, and stepping out of a building that no longer existed crashed
  the game. He now heads home like the building's other knights, and the
  attacker who was waiting for him gives up and goes home too.
- **Fixed: captured buildings getting their knight count wrong.** When a
  building fell while some of its old owner's knights were still busy with it
  (a second defender still fighting outside, or reinforcements on the way), a
  defender who won his fight could walk into the now-enemy building and join
  its garrison. Those knights could also take themselves off the new owner's
  count, which broke it. Knights from the old side now head home instead and
  leave the new owner's count alone.

## 1.2.4

- **Fixed: a one-second freeze every 10–15 seconds** in games against the AI.
  At every decision, each AI player tried to reconnect every one of its
  disconnected flags. A road that couldn't be built made the road search scan
  the whole map before giving up. Now the AI tries one disconnected flag per
  decision, taking them in turn. Its road search only crosses its own land and
  gives up after a fixed number of steps. Roads you place yourself are not
  affected.
- The same fix stops the AI getting stuck retrying roads it can never build.
- **Custom games: the AI now attacks.** It follows the same rules you do: it
  can only attack occupied military buildings on its border, and only with
  knights its own buildings can spare. It goes for the target where it
  outnumbers the defenders by the most, needing at least one knight more than
  the defenders (three more for a castle). Smarter opponents think more often,
  so they attack more often too.
- **Custom games: the AI builds towers on the front line.** When a new
  military site is near another player's land and it has the stone and planks
  to spare, it builds a tower instead of a hut.
- **Custom games: the AI settles within reach.** It used to put its castle as
  far from yours as the map allowed, which on a big map (the map wraps) is the
  other side of the world, so your borders might never meet. It now aims for a
  site about 40 steps from the nearest castle, or the furthest site on a map
  too small for that. On big maps it also considers the whole map, not just a
  few columns.
- Campaign missions are unchanged: their AI still neither attacks nor builds
  towers, and settles where it always has.
- **"Your settlement is under attack" comes once per attack wave**, when the
  first enemy knight of that wave reaches your building. It used to repeat for
  every fight at the door, so a castle holding off a big attack filled the
  message list. This applies to missions too.

## 1.2.3 — 2026-11-05

- **Fixed: crash when the AI tried to build a road across a segment that was
  no longer valid** (the 1.2.2 crash in `Map.get_obj`). That road is now just
  refused.

## 1.2.2 — 2026-10-31

- **New: screen shape setting.** The Fullscreen row in Options is now
  *Screen &lt;shape&gt;*: **Pixel** (square pixels, as before), **4:3** (the
  shape of the original's CRT, with no black bands on a 4:3 monitor) or
  **Fill** (the window's shape). Scaling keeps pixel rows even when the
  stretch is uneven. The window size follows the chosen shape.
- Option values you can click (Screen, Messages, Invert, Sfx) are drawn in a
  lighter green and turn white under the pointer.
- **Hotfix:** music, effects, both volumes, the message filter, drag
  direction, stereo and fullscreen are now remembered between launches (in
  `settlers.ini`).
- **Hotfix (Mac):** the app now has its own id, so its saves live in their own
  folder. Saves from the old folder are copied across on first launch.

## 1.2.1 — 2026-10-27

- **Fixed: crash when a knight was sent to a flag whose building link had gone
  stale** (introduced in 1.2.0). The link is now repaired to the right
  building instead of being cut.
- Serfs can no longer be requested for a building at a flag that has no
  building. Only transporters and geologists can be sent there.
- Guards added to the remaining places that trusted a flag, building, road or
  inventory link that could already be gone.

## 1.2.0 — 2026-10-26

*(1.1.9 was built but never announced; its changes are included here.)*

- **Fixed: crash in inventory updates** (`update_inventories_cb`, 1.1.7–1.1.9)
  caused by a flag still pointing at a building that no longer existed. Stale
  links are now detected, and they are also checked when a save is loaded.
- **Fixed: crash when a serf tried to enter a building that had just been
  destroyed.**

## 1.1.8 — 2026-10-21

- Save slot improvements.
- **Fixed:** a building popup could stay open after its building was gone.

## 1.1.7 — 2026-10-03

- New back button and on-screen helper.
- **Fixed:** building names displaying wrongly.
- **Fixed:** the load hint.

## 1.1.6 — 2026-09-30

- Alt (Windows) or Option (Mac) + click can now be used instead of clicking
  both mouse buttons.
- Clearer warning when an update is available.
- Serf fix.

## 1.1.5 — 2026-09-28

- Geologist confirmation fix.
- Reminder to save.

## 1.1.4 — 2026-09-22

A big round of AI work:

- AI decisions follow game time, so fast-forward speeds them up instead of
  changing how the enemy plays.
- Expansion is paced, and the AI no longer bursts out military huts or stalls
  with nothing to build.
- The AI repairs roads to buildings left disconnected, and its new roads join
  the real network instead of forming islands.
- It plans its economy, manages stone and weapons, and arms and occupies its
  garrisons.
- Enemy *intelligence* now works as in the original: it sets how often the AI
  thinks, which is the campaign's difficulty curve.
- An "AI did nothing" report and a simulation log, for diagnosing stuck games.

## 1.1.3 — 2026-09-18

- **Fixed: crash in the viewport** (offset guard, 1.1.2).
- macOS build fixes.

## 1.1.2 — 2026-09-17

- Birdsong is quieter and less frequent.
- Fixes to map panning and the geologist.

## 1.1.1 — 2026-09-14

- New victory art.
- New popup.
- **Fixed:** a toolmaker bug (a -1 value), plus other small fixes.
- Code cleanup.

## 1.1.0 — 2026-09-11

- Net play checks both players are on the same version before starting.
- Version check on the start screen (shows UPDATE when a newer build is out).
- Fullscreen start-up fixes and a borderless mode.
- Performance work, with a profiler (F3, temporarily disabled).
- The game catches up properly after a speed change.
- Net play and save fixes from player feedback.
- **Fixed:** knights fighting nobody ("shadow boxing") and wandering off.

## 1.0.9 — 2026-09-10

- Crash reports are captured more reliably.

## 1.0.8 — 2026-09-10

*(1.0.7 was built but never announced; its changes are included here.)*

- **German translation.**
- Custom maps in net play.
- Effects volume control.
- Window sizing fix.
- **Fixed:** crash report delivery.

## 1.0.6 — 2026-09-09

- Net play: leave a game, and get told when the host or the other player has
  left.

## 1.0.5 — 2026-09-09

- In-game chat for net play.
- Font update.
- Sound: birdsong and ambience, quieter effects, new sound dynamics.
- Tidier net play and mission panels.

## 1.0.4 — 2026-09-08

- Map generator changes, including terrain flattening.
- The minimap is cached, so it draws faster.
- Play reports.
- End-game fixes.
- **Fixed:** a transporter crash.

## 1.0.3 — 2026-09-08

- Crash reports: when the game stops, it offers to send what went wrong.
- Knights: return home properly, fewer traffic jams, no phantom or frozen
  knights, free roaming.
- End-game guards and a building overlay fix.

## 1.0.2 — 2026-09-07

- **Net play lobby**: host and join from the start screen.
- Load button.
- Reminder timers.
- Water transparency and tint, and better border graphics.

## 1.0.1 — 2026-09-06

The first public build. It included:

- The full game simulation, ported from Freeserf: serfs, roads, flags,
  buildings, transport and the economy.
- Missions with saved progress, victory and defeat.
- Enemy AI: expansion, economy and military.
- Military: attacks, sieges, building health, burning buildings.
- Save and load with multiple slots.
- Game speed control (one button that cycles), zoom, centre on castle, map
  drag direction setting.
- Two-player net play (lockstep), with desync detection.
- Full soundtrack, stereo effects with panning.
- Fullscreen (F10), cheats.
