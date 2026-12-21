extends Node
## Remembers two minutes of every number every machine reports, so a graph is already there when a window opens.
## A few machines are read after each simulation step; the one on screen (`watch`) is read twice a second.
const Show := preload("res://ui/widgets/show.gd")
const SPAN := 120.0
const PER_STEP := 3

var watch: Device
var _rows := {}                       ## uid -> {key: PackedVector2Array(time, value)}
var _queue: Array[Device] = []
var _next := 0
var _watch_in := 0.0

func _ready() -> void: Sim.stepped.connect(_on_step)
func series(d: Device, key: String) -> PackedVector2Array:
	return (_rows.get(d.uid, {}) as Dictionary).get(key, PackedVector2Array())

func _on_step(dt: float) -> void:
	if watch:
		_watch_in -= dt
		if _watch_in <= 0.0: _watch_in = 0.5; _read(watch)
	for i in PER_STEP:
		if _next >= _queue.size(): _refill(); return
		var d := _queue[_next]; _next += 1
		if d != watch and d.structure != null: _read(d)

func _refill() -> void:
	_queue = Show.devices(); _next = 0
	if _rows.size() > _queue.size():
		var alive := {}
		for d in _queue: alive[d.uid] = true
		for uid in _rows.keys():
			if not alive.has(uid): _rows.erase(uid)

func _read(d: Device) -> void:
	if not _rows.has(d.uid): _rows[d.uid] = {}
	var mine: Dictionary = _rows[d.uid]; var now := Sim.time
	for r: Dictionary in d.readouts():
		if not Show.numeric(r): continue
		var a: PackedVector2Array = mine.get(r.key, PackedVector2Array())
		if a.size() > 0 and now < a[-1].x: a.clear()                    # an older save was loaded
		a.append(Vector2(now, float(r.value)))
		if a.size() > 32 and now - a[16].x > SPAN: a = a.slice(16)
		mine[r.key] = a
func forget() -> void: _rows.clear(); _queue.clear(); _next = 0
