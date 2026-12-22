extends "res://sim/devices/_machine.gd"
## Fabricators, smelter, chemistry bench and galley. Same machine, different recipes (def.station, def.station_tier).
## `start(recipe, from, n)` pays for the whole batch at once and queues it; finished items land in inventory(), the tray.
const Progress := preload("res://data/items/progress.gd")
const IDLE_WATTS := 15.0
const TRAY := 12
const KEEP := 3
const TIER_SPEED := 0.6                   ## a better machine is this much faster per tier above what the recipe asks for
## per station: share of the power left in the room as heat, mol/s of CO2 while working
const EFFECT := {"smelter": [0.9, 0.08], "galley": [0.7, 0.004], "chem_bench": [0.5, 0.0], "fabricator": [0.4, 0.0]}

var queue: Array:                         ## [{id, n, paid: {item: count for one}}], the first is being made
	get: return state.queue
var progress: float:                      ## 0..1 of the item being made
	get: return state.progress
var _tray: Inventory
var _blocked := false                     ## the tray cannot take the next item

func _setup() -> void:
	priority = 2
	settings = {"keep": []}               # keep in stock: [{id: recipe, n}], at most KEEP
	state = {"queue": [], "progress": 0.0}
	_tray = Inventory.new(TRAY, "%s tray" % def.get("name", "Tray"))
func inventory() -> Inventory: return _tray
func station() -> String: return def.get("station", "fabricator")
func tier() -> int: return int(def.get("station_tier", 0))

## What this machine can make now: its station, its tier, and only what the player has the blueprint for.
func recipes() -> Array[String]:
	var out: Array[String] = []
	Progress.ensure_locks()
	for id: String in Registry.recipes:
		var r: Dictionary = Registry.recipes[id]
		if r.at == station() and int(r.get("tier", 0)) <= tier() and Game.knows(id): out.append(id)
	return out
## Recipes of this station that wait for a blueprint (tier aside).
func locked_recipes() -> Array[String]:
	var out: Array[String] = []
	Progress.ensure_locks()
	for id: String in Registry.recipes:
		if Registry.recipes[id].at == station() and not Game.knows(id): out.append(id)
	return out

## Seconds one run takes here at full power.
func duration(recipe_id: String) -> float:
	var r: Dictionary = Registry.recipes[recipe_id]
	return float(r.time) / (1.0 + TIER_SPEED * (tier() - int(r.get("tier", 0))))

## What is still short for n runs: {item: count}. Empty means it can start.
func missing(recipe_id: String, from: Inventory, n := 1) -> Dictionary:
	var out := {}
	if Game.creative: return out
	var need: Dictionary = Registry.recipes[recipe_id]["in"]
	for id in need:
		var short: int = int(need[id]) * n - (from.count(id) if from else 0)
		if short > 0: out[id] = short
	return out

func start(recipe_id: String, from: Inventory, n := 1) -> bool:
	if n < 1 or not recipes().has(recipe_id) or not missing(recipe_id, from, n).is_empty(): return false
	var paid := {}
	if not Game.creative:
		paid = (Registry.recipes[recipe_id]["in"] as Dictionary).duplicate()
		for id in paid: from.remove(id, int(paid[id]) * n)
	var last: Dictionary = queue[-1] if queue.size() > 0 else {}
	if last.get("id", "") == recipe_id and last.paid == paid: last.n += n
	else: queue.append({"id": recipe_id, "n": n, "paid": paid})
	return true

## Takes a queued batch out again and gives its materials back, to `to` first and into the tray for the rest.
func cancel(index := 0, to: Inventory = null) -> bool:
	if index < 0 or index >= queue.size(): return false
	var job: Dictionary = queue[index]
	for id in job.paid:
		var n: int = int(job.paid[id]) * int(job.n)
		if to: n = to.add(id, n)
		if n > 0 and _tray.room_for(id, n): _tray.add(id, n)
		elif n > 0:
			job.n = ceili(float(n) / float(job.paid[id])); return false      # nowhere to put it: keep the remainder queued
	queue.remove_at(index)
	if index == 0: state.progress = 0.0; _blocked = false
	return true

## Line `index` of "Keep in stock": this many of what the recipe makes. n < 1 or "" takes the line out. Nothing works through them yet.
func set_keep(index: int, recipe_id: String, n: int) -> void:
	var lines: Array = settings.keep
	if index < 0 or index >= KEEP: return
	if recipe_id == "" or n < 1:
		if index < lines.size(): lines.remove_at(index)
	elif index < lines.size(): lines[index] = {"id": recipe_id, "n": mini(n, 20)}
	else: lines.append({"id": recipe_id, "n": mini(n, 20)})

## Seconds until everything queued is done, at full power.
func time_left() -> float:
	var t := 0.0
	for i in queue.size(): t += duration(queue[i].id) * (float(queue[i].n) - (state.progress if i == 0 else 0.0))
	return t

func demand(_port: int) -> float:
	if fault() != "": return 0.0
	return float(def.watts) if not queue.is_empty() and not _blocked else IDLE_WATTS

func tick(dt: float) -> void:
	active = false; status = fault()
	if status != "": return
	status = power_fault()
	if status != "": return
	if queue.is_empty(): status = "Nothing queued"; return
	var job: Dictionary = queue[0]
	if not Registry.recipes.has(job.id): queue.remove_at(0); state.progress = 0.0; return
	if _blocked and not _fits(job.id): status = "Tray is full"; return
	_blocked = false; active = true
	var e: Array = EFFECT.get(station(), [0.4, 0.0])
	add_waste_heat(float(def.watts) * powered * e[0] * dt)
	if e[1] > 0.0: room().mix.add(Defs.Gas.CO2, e[1] * powered * dt, room().temp)
	Hazards.spark(self, dt, 0.6 if station() == "smelter" else 0.2)
	state.progress += dt * powered / duration(job.id)
	if powered < 0.95: status = "Low power"
	while state.progress >= 1.0 and not queue.is_empty():
		if not _fits(job.id): state.progress = 1.0; _blocked = true; status = "Tray is full"; return
		_deliver(job.id)
		state.progress -= 1.0; job.n -= 1
		if job.n <= 0:
			queue.remove_at(0)
			if queue.is_empty(): state.progress = 0.0; return
			state.progress *= duration(job.id) / duration(queue[0].id); job = queue[0]

func _fits(id: String) -> bool:
	var out: Dictionary = Registry.recipes[id].out; var free := 0; var need := 0
	for s in _tray.slots: free += int(s.is_empty())
	for i in out:
		if not _tray.room_for(i, out[i]): return false
		need += int(_tray.count(i) == 0)
	return need <= free
func _deliver(id: String) -> void:
	var out: Dictionary = Registry.recipes[id].out
	for i: String in out:
		_tray.add(i, out[i], _fresh(i)); Events.crafted.emit(i, int(out[i]))
	if Sim.running: Sfx.play("craft_done", world_pos())
## New gas bottles leave the machine full of nothing, but with the meta the bottle station expects.
func _fresh(id: String) -> Dictionary:
	return {"mix": GasMix.new().to_data()} if Registry.item(id).get("cat", "") == "gas" else {}

func readouts() -> Array:
	var now := "Idle"
	if queue.size() > 0:
		var out: Dictionary = Registry.recipes[queue[0].id].out
		now = "%s, %d to go" % [Registry.item_name(out.keys()[0]), queue[0].n]
	return [
		{"key": "making", "label": "Making", "value": now, "unit": "", "kind": "text"},
		{"key": "progress", "label": "This one", "value": state.progress * 100.0, "unit": "%", "kind": "bar", "min": 0.0, "max": 100.0},
		{"key": "queued", "label": "Batches queued", "value": queue.size(), "unit": ""},
		{"key": "time_left", "label": "All done in", "value": time_left(), "unit": "s"},
	]
