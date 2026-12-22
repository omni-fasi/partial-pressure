# PARTIAL PRESSURE

PARTIAL PRESSURE is a first-person survival engineering game set on the seabed, described as "Stationeers, but underwater". Every room holds real gas, every hull panel carries a real load, and every watt comes from a source the player has to build or find. The game runs solo and offline on Linux and Windows, built with Godot 4.7.

The central choice is the pressure the player lives at. At one atmosphere the habitat is comfortable and breathable, but the hull carries the whole weight of the ocean, so airlocks and decompression are required. At ambient pressure the hull carries nothing and a moon pool can stay open, but at depth normal air is toxic (nitrogen narcosis and oxygen toxicity), so the player must mix trimix and later heliox, and cannot simply surface again. Deeper levels make both options harder in different ways.

The loop is to dive with limited gas, mine or salvage material, return, build and wire machines, deal with whatever drifts out of balance (CO2, tide slack, a leak, cold), and then go deeper for the material that solves the next depth tier. The goal is to reach and re-power Station KESTREL at 900 m in the trench. Design notes are in `docs/DESIGN.md`.

Machines are put together by hand: a frame, its parts, one weld. Holding the button builds the whole machine at once, and four ready-made rooms can be placed in one go. Submarines are built the same way at a drydock, started for the first time, taken on a sea trial that names what is wrong with them, and kept as designs. The map is random and follows the seed: reefs, a canyon, caves, wrecks with parts worth unbolting, and an abandoned mining town.

## How to play

Start the game from the application menu entry "Partial Pressure", or from a terminal:

```
~/Projects/partial-pressure/play.sh
```

`play.sh` runs `build_out/partial-pressure.x86_64` when that export exists. Otherwise it runs the project in the Godot editor runtime with `godot --path .`. When `nvidia-smi` works, it also sets the NVIDIA PRIME render offload variables. Any arguments are passed through to the game.

On Windows, unpack `PartialPressure-windows-x86_64.zip` and run `PartialPressure.exe`; keep it in the same folder as `PartialPressure.pck`. The game is not signed, so Windows may ask once: choose "More info", then "Run anyway". A graphics card with Vulkan is needed.

`tools/export.sh` makes both builds (Godot 4.7.2 with its export templates).

## Default controls

These are the defaults from `core/input_actions.gd`. Settings may rebind them.

| Action | Control |
|---|---|
| Move forward | W |
| Move back | S |
| Move left | A |
| Move right | D |
| Jump / swim up | Space |
| Crouch / swim down | Ctrl |
| Sprint | Shift |
| Use | F |
| Alternate use | R |
| Use tool | Left mouse button |
| Tool option | Right mouse button |
| Inventory | Tab |
| Build menu | Q |
| Rotate part | E |
| Lamp | L |
| Switch breathing gas | G |
| Helmet on/off | H |
| Handbook | J |
| Sonar map | M |
| Systems overlay | O |
| Pause | Escape |
| Quick save | F5 |
| Slot 1 to Slot 8 | 1 to 8 |
| Next slot | Mouse wheel down |
| Previous slot | Mouse wheel up |

## Folder overview

| Folder | Contents |
|---|---|
| `core/` | Shared definitions, including the default input actions |
| `sim/` | Gas, pressure and physiology simulation |
| `world/` | Terrain and world content |
| `player/` | Player character |
| `vehicles/` | Submersibles and other vehicles |
| `ui/` | Menus, HUD and overlays |
| `main/` | Entry scene and start-up |
| `data/` | Game data definitions |
| `art/` | Source art |
| `audio/` | Audio sources |
| `assets/` | Imported textures, fonts and models (see `assets/textures/SOURCES.md` and `CREDITS.md`) |
| `tests/` | Test scripts and the headless test runner |
| `tools/` | Development and build scripts |
| `docs/` | Design document and research notes |
| `build/` | Intermediate build output (empty) |
| `build_out/` | Export output |

## Running tests

Tests are run through `tools/gd`, a wrapper around headless Godot with a memory cap and a timeout.

```
tools/gd check a.gd b.gd ...        compile-check scripts
tools/gd test tests/test_x.gd ...   run test scripts headless (see tests/runner.gd)
tools/gd shot tests/shot_x.gd ...   run scripts rendered offscreen on the NVIDIA GPU, for screenshots
tools/gd import                     re-import assets and rebuild the class cache
```

The timeout defaults to 55 seconds and can be changed with `GD_TIMEOUT=secs`. `tools/gd` imports assets automatically before `check`, `test` and `shot` when the class cache is out of date.

## Building an export

From the project root:

```
tools/export.sh
```

The script exports the "Linux" preset from `export_presets.cfg` to `build_out/partial-pressure.x86_64` in release mode, then lists the contents of `build_out/` and prints its total size. The export requires the Godot 4.7 export templates to be installed.
