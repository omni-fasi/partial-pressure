extends Node
## Global signal bus. Emit here when something happens that another system may care about.
@warning_ignore_start("unused_signal")

# --- messages to the player
signal toast(text: String, kind: String)                       ## kind: info | good | warn | bad
signal radio(speaker: String, text: String)                    ## subtitled voice/log line
signal alarm(id: String, text: String, level: int)             ## 0 cleared, 1 caution, 2 danger

# --- structures (Structure also has its own local signals; these are for global listeners)
signal structure_added(structure: Structure)
signal structure_removed(structure: Structure)
signal panel_creak(structure: Structure, key: Vector4i, ratio: float)
signal panel_breached(structure: Structure, key: Vector4i)
signal panel_ruptured(structure: Structure, key: Vector4i)
signal line_burned(structure: Structure, line: Line)
signal line_burst(structure: Structure, line: Line)
signal explosion(world_pos: Vector3, energy: float)            ## H2 and such. Joules on the game scale: ~100 kJ hurts across a room, 500-600 kJ is the most
signal gas_vented(world_pos: Vector3, moles_per_s: float)      ## bubbles into the sea

# --- player and world
signal player_died(cause: String)
signal player_respawned()
signal item_gained(id: String, count: int)
signal built(kind: String, id: String, structure: Structure)   ## kind: panel | device | line | sub
signal removed(kind: String, id: String, structure: Structure)
signal crafted(id: String, count: int)
signal device_used(device: Device)
signal scanned(id: String)
signal learned(blueprint: String, from: String)                   ## a blueprint became known (Game.learn)
signal discovered(id: String)                                  ## biome, wreck, creature, log
signal depth_record(metres: int)
signal docked(sub: Node, structure: Structure)
signal undocked(sub: Node)

# --- built by hand (docs/ROUND4.md)
signal part_fitted(device: Device, slot: int, item: String)    ## into a frame, or by a swap
signal part_taken(device: Device, slot: int, item: String)     ## out of a frame, or by a swap (then part_fitted follows)
signal assembly_finished(device: Device)                       ## a frame became a machine
signal stowed(count: int, lockers: int)                        ## things put away at once, and into how many lockers
signal boat_started(structure: Structure, first: bool)
signal trial_done(structure: Structure, sheet: Dictionary)     ## sea trial over; the sheet is helm.state.sheet
signal salvage_taken(item: String, find_id: String)

# --- session
signal game_started(is_new: bool)
signal game_saving(data: Dictionary)                           ## systems add their own key
signal game_loading(data: Dictionary)
signal objective_changed(objective: Dictionary)
