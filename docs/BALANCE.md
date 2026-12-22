# Balance

Measured with the game's own code: `tests/test_explorable.gd` (12 worlds) and `tests/test_balance.gd`, helpers in `tests/balance_kit.gd`.
Run them after changing a recipe, a cost, `world/pois/layout.gd`, `world/resource_field.gd` or `sim/physiology.gd`.

## Targets

| What | Target |
|---|---|
| Something to see, cut or enter on a straight swim, 9 times in 10 | 45 s on the shelf, 60 s deeper; never over 120 s |
| Seabed (to 330 m) over 90 s from every named place | under 4% |
| Required trip, one way | under 6 min; home alive with over 5 min of gas |
| Longest single step, flawless play | 15 min wanted, 18 min allowed |
| Hazard, first warning to death | over 2 min; over 40 s with no gas or deadly air |
| Materials of a plan | never from deeper than the plan |
| Decompression owed, tubes / shelf and canyon | under 10 min / about 5 min |
| Held in the lock after a tubes trip | about 2 min; the rest passes while driving or working |
| Slow, slightly lost swim in the tubes, plain suit | over 33.5 C all the way, lock included |

## The map, 12 worlds

| | Before | After |
|---|---|---|
| Finds per world | 54 | 60 |
| Finds lying within 90 m of another | 11 to 20 | 0 to 6 |
| Seabed over 90 s from every named place | 4 to 13% | 0 to 2% |
| Anything at all, shelf: median / p90 / worst | 10 / 29 / 80 s | 10 / 29 / 89 s |
| Anything at all, deeper: worst | 67 s | 67 s |
| Named places only, shelf: median / p90 | 78 / 167 s | 77 / 167 s |
| Named places only, plain: median / p90 | 36 / 173 s | 41 / 120 s |
| Named places only, below 330 m: median | over 239 s | 198 s |

"Anything" counts ore and seeps. A diver who swims blind in a straight line meets a named place no more often than before on the shelf;
one who looks at the map or sonar always has one within 90 s. Below 330 m named places are sparse: that is boat country.
Cave rewards can be reached by a diver's body in all 12 worlds.

## Trips, three worlds, 90 s of work at the end

| Trip | Gear | Depth | One way | Least gas | Result |
|---|---|---|---|---|---|
| Container, supply boat | as issued | 23 to 41 m | 27 to 92 s | 18 min | fine |
| The Sink, rim | as issued | 30 to 32 m | 87 to 134 s | 22 min | fine |
| Detector, lift bag plans | two lander bottles, fins | 25 to 50 m | 61 to 197 s | 13 min | fine |
| Pinger plan | same | 66 to 87 m | 133 to 247 s | 6 min | drunk (0.76) |
| The Sink, deepest room | same | 82 to 85 m | 130 to 167 s | 7 min | drunk (0.74) |
| Chamber plan | rebreather, lander gas | 86 to 112 m | 177 to 263 s | 33 min | very drunk (0.97). Before: 100 to 150 m |
| Vents, from the lander | rebreather, plain suit | about 200 m | about 4 min | 31 min | hypothermic, 31.7 to 32.3 C, every world (dead before: the stops on the way up were longer) |
| Tubes, from a boat | same | 222 to 235 m | 4 min wet in all | 34 min | unhurt, coldest 35.8 C (was 33.5) |

## Coming up

Gas leaves the blood 24 times faster than it enters (`Physiology.WASHOUT`), but only while there are no bubbles. Uptake, no-stop times
and what a fast ascent does are unchanged. The body, the HUD's time, the airlock and the chamber's forecast share `Physiology.exchange()`.

| Tubes trip from a boat, three worlds | Before | After: in the lock | After: aboard |
|---|---|---|---|
| Swim, cabin at the lander's 3.4 bar | 54 to 56 min | 136 to 142 s | 1 min |
| Scooter, same cabin | 47 to 48 min | 118 to 122 s | 1 min |
| Swim, cabin at 5 bar | - | 108 to 112 s | 2.4 min |
| Swim, cabin at 1 atm | - | 148 to 152 s | none |
| Scooter, cabin at 1 atm | - | 126 to 130 s | none |

"Before" is the whole wait. "Aboard" is down to 1 atm, and only matters to somebody who goes there. These figures come from the trip
model; in the simulated lock four minutes at 230 m cost 125 s into 1 atm, 91 s into 3.4 bar and 75 s into 5 bar.

| Dive out of the lander, all the way to 1 atm | 5 min | 15 min |
|---|---|---|
| 30 m | 1.7 min | 1.8 min |
| 60 m | 2.6 min | 3.3 min |
| 90 m | 3.6 min | 4.6 min |
| 130 m | 4.8 min | 6.1 min |

Living at 40 m and going straight up in stops: 2.9 min, was 71. Straight from the lander to 1 atm still bends in a minute (0.64) and
kills in about 4 min. Waiting that out takes 15 min because the bubbles block the way; the chamber treats it in about 2.

## Cold in the tubes

The water round the seeps and in the warm room is 31 C (`SimWorld.warmth`), as the survey log always said. The rest of the tube is 7 C.

| Plain suit, three worlds | Before | After |
|---|---|---|
| Straight swim, coldest | 33.5 C | 35.8 C |
| 0.7 of the speed, lost for 90 s | back at 31.7 C, hypothermic | 33.8 to 34.0 C, unhurt |
| Never finds warm water, turns back a minute after the warning | 33.9 C | 33.9 C |
| Never finds warm water, slow, lost, works two minutes anyway | back at 31.7 C, hypothermic | same |

## Air and body

| Depth | 12 L bottle, swimming | Resting | Rebreather |
|---|---|---|---|
| 10 m | 27 min | 68 min | 54 min |
| 25 m | 15 min | 39 min | 53 min |
| 50 m | 9 min | 22 min | 52 min |
| 90 m | 5 min | 13 min | 51 min |
| 200 m | 2 min | 6 min | 48 min |

- Working at home from 80 food and 80 water, water falls to 20 after 28 min.
- Lander: oxygen for 530 min, lime for 227 min, for one resting diver.
- Buoy air at the lander's depth is 65 kPa O2. Never leaving it: first warning at 139 min, no health lost in 6 hours. Half the day outside: lung 0.10. Left alone.
- Plain suit at 230 m on helium: cold warning at 50 s, hypothermia at 294 s, dead at 535 s.
- A bottle found at 230 m: 241 kPa O2 before (convulsion in 1:01), 100 kPa now.

## Pace

Minutes of flawless play: real ore positions, recipe times, 9 s to place each piece. A person needs perhaps two or three times this; that factor is a guess.

| Reached | Minutes |
|---|---|
| First room | 7 to 8 |
| Oxygen of your own | 11 to 12 |
| Scooter | 22 to 23 (25 when it needed titanium) |
| First tape read | 30 to 32 |
| Rebreather | 41 to 42 |
| Boat | 64 to 65 |
| Heated suit | 73 to 75 |

The longest step is the boat, 16 to 17 min (18 to 19 before titanium got cheaper). Every other step is under 10.

## Changes

| Change | Why |
|---|---|
| Finds take the emptiest of 12 good spots; 4 more debris fields, 1 container group, 1 lifeboat | dead zones and heaps |
| A plan's fallback spot stays near its depth and ring | it could land anywhere on an unlucky seed |
| Chamber plan 95 to 115 m, was 100 to 150 | killed a diver on the gas of that point |
| Scooter and twin set in steel | both plans come before titanium |
| 2 ilmenite make 2 titanium plates, was 1 | the boat was the one grind |
| Found bottles mixed from pressure; cave divers' boxes hold lean helium | poison at depth, and helium came only from the vents that need it |
| Bottle card shows its depth range | a lean bottle is a trap in the shallows |
| Boat before vents and tubes | the swim ends in hypothermia in every world |
| Airlock eases a loaded diver up and shows the time | it refused, or bent him |
| Warm water at the tubes' seeps | margin before hypothermia |
| Saves keep the places of finds and caches | a new layout must not move what somebody has found; older saves get the first layout back from their seed |
| Hints for draining, water, deep gas, the boat's lock | nobody said it |

## For a human to judge

Whether the dark is tense or tiring, whether being drunk at 80 m is fun, how hard the boat is to build and steer, the real pace, and whether two minutes in the lock feel tense or idle.

## Salvage parts and encounters (round 4)

Measured by `tests/test_salvage.gd` on 12 worlds, gear as issued, 30 s of work at the part.

| Part | On | Depth, 12 worlds | From the lander | How it comes home |
|---|---|---|---|---|
| Trawler gearbox | the shallow trawler | 26 to 42 m | 147 to 424 m, 64 to 180 s | pockets, home with over 23 min of gas |
| Lander cell pack | the shallow lander | 27 to 48 m | 197 to 423 m, 83 to 180 s | pockets, home with over 21 min |
| Dive ship pump | Halcyon | 69 to 139 m | as the ship | pockets |
| Brass propeller | a second trawler, stern | 35 to 48 m | - | lift bag |
| Winch motor | the barge with the lift bag drawings | 38 to 49 m | - | lift bag |
| Aircraft propeller | the shallowest aircraft | 64 to 156 m | - | lift bag |

One trawler and one lander were added to every world (28 to 48 m preferred, within 430 m) so the two first parts are in reach. No
other find moved. A part takes 4 s to unbolt. The drifter passes once a game day within 125 m of the lander for 8 minutes and holds
what a survey crate holds, with a data tape on half the days.
