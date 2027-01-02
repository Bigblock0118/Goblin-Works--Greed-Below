# M5b · Something Lurks Below

**Status:** Started. The main rules are decided (2027-01-01), and three creatures can be fought in the Creature Test Burrow (2027-01-02).
**Goal:** Digging deep wakes creatures, so going down for richer ore becomes a risk you build for and fight through.
**Dependencies:** [M4 exit gate](m4-shared-world-and-coop.md) passed. Creatures need deep ground, and land that loads around each player.
**Decisions:** [004 Dig Anywhere](../decisions/004-dig-anywhere.md) · [002 Building & Parts](../decisions/002-building-and-parts.md)
**Back to:** [ROADMAP](../../ROADMAP.md)

---

The quarry has no creatures. It is finished first, and its scored test stays free of them.

## Decided

- **Digging deep wakes creatures.**
- **Goblins build defenses and fight by hand.** Gates, traps and contraptions come from the normal parts, and goblins also carry hand weapons.
- **Creatures jam and break machines, and it can always be repaired.** They stop machines and knock parts loose. Players fix them on the spot and never lose the build or its cargo.

## What works so far

Choose **Creature Test Burrow** in the main menu. It is a small dug-out burrow under the grove that counts as deep ground. It has its own save, so the campaign and the scored quarry are not touched. The code is in `game/creatures/`, and the path search and wedged machines are in `factory/rules/`.

- **M5b.1:** One Rock-Borer Grub finds its way through dug tunnels and around parts. The host runs it, and guests see it.
- **M5b.2:** Any hand tool hits it. Guests see their own hits at once and the host decides. Two people on separate computers still have to try this.
- **M5b.3:** Digging and loud machines in deep ground build up noise. Dust, creaks and shaking lamps come first, then a 12 second warning.
- **M5b.4, first traps:** Creatures press trip plates, so a plate can drop a gate. A part that falls or swings into the grub hurts it and lays it flat. A powered drop hammer pounds even with no ore: it is the loudest thing underground, so it lures the grub over and hits it. At 15 rpm or more it strikes before the grub can wedge it. The burrow has one of each to copy, and Backspace sets a fallen gate again. Goblins don't set plates off.
- **M5b.5, weapons:** Keys 7 to 0 hold a skillet and pot lid (hold right click to block), a boot launcher that kicks back, a steam kettle, a slime jar and a blasting keg. Each is crafted in a campaign, and free in sandbox games and the burrow. What they do is in `game/creatures/arms.gd`. Any hand tool also knocks a wedged machine loose.
- **More creatures:** The burrow sends each kind in turn. Under open rock the **Rock-Borer Grub** comes from 16 m of cover, the **Cave Silk-Stalker** from 30 m and the **Ironback Delver** from 60 m. What sets them apart is in `game/creatures/habits.gd`.
  - The stalker is blind and hears goblins move. It creeps along the roof until it is over one, hangs there for a second and drops. It spins silk over machines. Steam sends it running and takes the silk off, and it keeps out of the light of a work-lamp (6 m).
  - The delver scrapes the floor and then charges in a straight line. If it hits a wall it is dazed, and slime makes it skid further. Its plates turn a light hit from the front unless it is dazed. It knocks plain oak loose, which stays where it is until E sets it straight. Oak with iron straps (the normal retrofit, I) stops it.
- **Tactics:** Each kind goes about it differently, and players can learn how.
  - The grub is after machines. It walks past a goblin to get at one that runs, unless they come within 3.5 m or hit it.
  - The stalker picks on whoever is alone. It follows along the roof behind them for 5 seconds, moving only when they move, before it goes for them. Walking right under it sets it off sooner.
  - A grub or stalker with 2 strength left runs off once, and comes back with 2 more if nobody finds it within 6 seconds. With nowhere to run it fights on. A delver never runs.
- **The thief:** From 30 m of cover the **Swagback** takes its turn, if there is anything to take. It never bites. It lifts up to 4 things out of a chest, bin, hopper or machine, runs off and hides, and runs again twice when it is found. It keeps 3 m away from a goblin, so standing by a store guards it. Any hit makes it drop everything into the stock. Nobody finding it does the same after 90 seconds, and so does anything else that ends it. Its code is in `game/creatures/thief.gd`, and the goods are counted in `factory/rules/src/loot.rs`.
- **Waves:** One goblin in the deep draws one creature at a time. More goblins, and the greed zone, draw up to three, 7 seconds apart. Then it is quiet for 30 to 45 seconds.
- **The choice:** The pause menu sets how creatures treat goblins in this game: attack, only hit back (they still chew on machines), or peaceful. It is saved with the game, and only the host can change it.
- **Sounds:** Each creature has a voice before it strikes, at a machine and when hurt, and each weapon has its own sound. `tools/audio/creature_sounds.py` makes them with ElevenLabs.
- **M5b.5, in part:** Goblins have three hearts. A beaten goblin can be helped up for 15 seconds, or wakes at camp with everything they carried.
- **M5b.6, in part:** The grub wedges machines. They stop, keep their cargo, and are freed in place with E.

The same rules already apply wherever the map is deep enough. Still to do: a playtest on two computers.

First numbers, to be tuned by playing: the grub takes 6 hits, rears up for 0.8 seconds before it bites, and moves slower than a walking goblin. The stalker takes 5 and the delver 12. The deep stays quiet for 30 to 45 seconds after a fight.

## What it costs

Fighting by hand adds a whole combat system: aiming, hits, health and weapons, all kept in step between up to four players. Together with creatures that can walk through tunnels players keep changing, this is one of the largest pieces of work in the plan. It doesn't slow the quarry, because nothing in the quarry depends on it.

## Settled design decisions (locked 2027-01-02)

| Question | Locked Decision |
| --- | --- |
| What wakes creatures besides depth? | **Cover depth (`D >= 16 m`) + machine/digging noise together** (making quiet Crushing Rollers & Silk Cables stealthier underground than loud Drop-Hammers). |
| Is anywhere safe? | **Yes.** Shallow crust (`D < 16 m`) and the `M3` Quarry safe envelope (`Y >= -18 m`) never wake anything; zero surface raids. |
| What happens when a goblin is beaten? | **15 s co-op revive** on knees, or wake soot-covered at the nearest lit surface camp brazier with **100% of tools and carried cargo conserved**. |
| What are the weapons? | **Normal-kit contraption traps** (trip-plate drop-gates, hammer smashers, thumper decoys, floodlamps) **plus craftable slapstick goblin weapons** (Wrench/Pick, Cast-Iron Skillet & Pot-Lid, Spring-Boot Punt Gun, Screaming Kettle Steam-Lance, Marsh-Slime Jar, and *"Do Not Light Indoors"* Blasting Keg). See [Open Areas Plan](../open-areas-plan.md). |

## Work packages

- **`M5b.1` One creature in dug ground (`GW-006`):** Prove that one creature can find its way through tunnels that players keep changing, with the host in charge and four players connected. Do this before making more.
- **`M5b.2` One fight (`GW-007`):** One weapon, one creature and two players on separate computers. Hits must feel right for the guest as well as the host. Do this before adding weapons.
- **`M5b.3` Waking and warning:** Dust, sounds and shaking lamps give warning before anything appears.
- **`M5b.4` Defenses from the normal kit:** Gates, barriers and traps driven by the same hinges, winches and power as everything else. No separate turret system.
- **`M5b.5` Weapons, health and recovery:** A small set of hand weapons, and a clear result when a goblin is beaten.
- **`M5b.6` Damage and repair:** Jammed and loosened parts show what is wrong and how to fix it. The iron count still adds up after an attack.
- **`M5b.7` Look and sound:** Creatures follow the [art style](../art-style.md). They should be frightening enough that a goblin's panic is funny.

## Exit gate

Two players dig deep, get a warning and wake a creature. They hold it off with something they built and by fighting. They repair the damage and carry on. Save, reload and reconnect during the attack leave every player with the same creature, the same damage and the same cargo. The frame stays within the budgets in [Decision 001](../decisions/001-engine-and-physics.md).

## Fallback

- If creatures can't follow changing tunnels reliably, let them come out of the rock at set spots near the players instead of walking long distances.
- If fighting feels poor for guests in co-op, use fewer, slower creatures with clear wind-ups before cutting hand weapons.

## Regression test added

`game/tests/creature_gates.gd`, run by `run_tests.gd`: wake a creature, block it, beat it, save and reload during the attack, and count the cargo.
