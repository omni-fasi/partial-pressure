# PARTIAL PRESSURE: design

First-person survival engineering on the seabed. "Stationeers, but underwater": every room has real gas in it, every hull panel
carries a real load, every watt comes from somewhere. Solo, offline, native Linux, Godot 4.7.

## The one idea
**You choose what pressure to live at.** Either
- **one atmosphere**: comfortable, normal air, but the hull carries the whole ocean and you need airlocks and decompression; or
- **ambient pressure**: the hull carries nothing and a moon pool just stays open, but at depth normal air poisons you
  (nitrogen narcosis, oxygen toxicity), so you must mix trimix and later heliox, and you cannot simply go "up" again.
Deeper = both options get harder in different ways. Everything else in the game hangs off this choice.

## Loop
Dive with limited gas -> mine / salvage -> return -> build and wire machines -> something drifts out of balance (CO2, tide slack, leak,
cold) -> fix it -> go deeper for the material that solves the next depth tier.

## Tiers
| Tier | Depth | New problem | New answer |
|---|---|---|---|
| 0 shelf | 15-60 m | air, CO2, slack tide | current turbine, battery, electrolyser, lime scrubber, moon pool |
| 1 slope and vents | 60-330 m | crush depth, narcosis, cold, dark | titanium, trimix, heated suit, rebreather, submarine, vent power, helium |
| 2 wall and trench | 330-960 m | HPNS, crushing load, things that hunt | composite, heliox, hard suit, reactor, big submarine |
Goal of the story: reach and re-power **Station KESTREL** at 900 m in the trench, find out why it went silent, choose what to do.
The world is a real sandbox after that. Creative mode exists.

## Numbers (real physics, compressed time)
- Metabolism runs 60x (Defs.METABOLIC_SCALE). Resting diver 0.0112 mol O2/min real -> 0.67 mol/min in game, working x3; CO2 out = 0.85x.
  A sealed 4-cell room goes bad from CO2 in roughly 10 to 40 minutes. CO2 always bites before O2. That is the first lesson.
- O2: below 16 kPa impaired, 12 grey-out, 10 death. Above 50 kPa slow lung damage, above 140 kPa CNS toxicity, above 160 kPa convulsions soon.
- CO2: 0.5 kPa stale, 1 headache, 2 fast breathing and blur, 4 collapse risk, 8 unconscious.
- Narcosis by ppN2: 240 kPa noticeable, 320 errors, 470 impaired, 630 stupor. Helium has none, but costs 4x the body heat and causes
  tremor (HPNS) above 1600 kPa total unless there is about 5-10% nitrogen in the mix.
- Bends: fast/medium/slow tissues (game half-times about 1.5, 6 and 20 minutes), supersaturation ratio decides. A short dive is free. Living at 3.4 bar and
  stepping into 1 bar is not.
- Panels: steel 5.6 bar, titanium 26 bar, composite 102 bar of difference.

## Rules we took from players of Stationeers, Subnautica, Barotrauma, ONI (docs/research/players.md)
1. Teach one system at a time. 2. Every hazard readable on the HUD with a trend and "time until it matters". 3. Failure must be
recoverable: there is always a crank, an ampoule, a bailout. No restart spirals. 4. Say *why* something does not work, on the machine itself.
5. Low-tedium building: snapping, auto-routed lines, refunds in full. 6. Keep the dread: darkness, silence, creaking hull; never narrate while the player is
in danger. 7. Late game changes the rules (new gases), not just the numbers. 8. Autosave with rotation. 9. Big bases must stay fast.

## Look
1970s saturation-diving hardware, used hard: off-white enamel, safety orange, black rubber, brass fittings, hazard stripes, amber and green
lamps. Warm light inside, cold teal-black outside. Windows full of dark water. Nothing glossy-sci-fi, no holograms, no neon.
Sound: pumps, relays, creaks, your own breathing. Music almost never.

## Voice
Dry, competent, slightly tired. Short sentences. Machines state facts ("No power", "Cartridge spent"). No exclamation marks, no lore dumps.
