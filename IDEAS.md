# Ideas

Backlog of ideas for later. Nothing here is built yet.

## Officer personalities

Different Officers read the same situation differently. Most of it is just a
different set of the numbers that are constants in `officer.gd` today (fallback
range, charge count/time, early-reinforce odds, guard distance, squad size),
plus one signature behavior each.

- **Coward**: falls back early and stays back; always reinforces early instead
  of coin-tossing; hides behind pillars; runs when his last Grunt dies.
- **Hothead**: charges with only 2 Grunts near you and holds it longer; rarely
  falls back; jumps into the fight himself when down to 1 Grunt. Easy to bait.
- **Tactician**: tight guard arc, surround ring that closes in over time;
  calls flanks (half surround, half wait to charge); reinforces less often but
  in bigger squads.
- **Showboat**: shouts constantly; Grunts get a buff while a shout is up, so
  killing him pays off; fragile.

Notes:
- Needs a visual tell per personality (antenna tip color, hat shape, shout style).
- Plays into the two-Officer reinforce rule, e.g. a Coward + Hothead pair.

## Gun Brute

For when there's more map variety (corridors, long lanes). Exists to shut down
lanes.

- Plants at the end of a lane and sprays sustained fire down it. You go around
  or break line of sight, not through.
- Slow to move and turn, long spin-up: deadly head-on, weak from the side.
- Big held lane telegraph, like the Brute's charge lane.
- **Friendly fire**: one of the few enemies whose attacks hit other enemies.
  You can bait him into shredding his own Grunts.
- **Unless a Protector is present**: then allies are immune to his fire. That
  makes the Protector a priority target, and killing it turns the Gun Brute
  into a weapon against his own side.

Open questions:
- Does a Protector protect allies map-wide, or only those inside its aura?
- Do Officers avoid ordering Grunts into his lane? (Could depend on personality.)
- Which other enemies get friendly fire? (Brute slam/charge?)
- Implementation: damage needs a source tag so `take_damage` / `is_protected`
  can block his bullets; the lane/line-of-sight logic is the bigger job.

## Skill tree: baseball pierce progression

Base game: full-charge pierce stops after 3 enemies with 35% falloff per enemy
(`PIERCE_MAX` / `PIERCE_FALLOFF` in `baseball.gd`). Buying pierce back is a
Pitcher-tree path, ending in infinite pierce late game:

- Early node: +1 pierce target.
- Mid node: less falloff (e.g. 0.65 -> 0.8).
- Late capstone: unlimited pierce, no falloff (the original "busted" ball).
  Maybe still only staggers the first enemy, or that's a separate node.
