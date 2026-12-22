extends RefCounted
## Haldane on paper: which cells each building takes, where its doors and windows are, which rooms hold trapped gas.
## Cells are on the town's own structure grid (2.5 m, x east along the street, z south towards the dock, y 0 the ground floor).
## The tram tube runs behind the north row at z = 0; the street is z 5..7; the south row fronts the street at z = 8.
const CELL := 2.5
const SPAN := Vector2i(32, 21)                     ## cells the whole town plan covers (x, z), dock and bore included
const MIDDLE := Vector2(16.0, 9.5)                 ## cell coordinates of the town's middle: the site origin sits here

## Buildings. lo/hi are inclusive cell corners. front: the street door (cell, direction). back: the tube door, if any.
## breaker: where its breaker sits on the outside wall (cell, direction out of the building, u along the wall).
const B := {
	"dorm_b": {"name": "Dormitory B", "short": "DORM B", "lo": Vector3i(0, 0, 1), "hi": Vector3i(3, 1, 2), "front": [Vector3i(1, 0, 2), Vector3i(0, 0, 1)],
		"breaker": [Vector3i(2, 0, 2), Vector3i(0, 0, 1), 0.55], "no": "4"},
	"dorm_a": {"name": "Dormitory A", "short": "DORM A", "lo": Vector3i(6, 0, 1), "hi": Vector3i(9, 1, 2), "front": [Vector3i(7, 0, 2), Vector3i(0, 0, 1)],
		"breaker": [Vector3i(8, 0, 2), Vector3i(0, 0, 1), -0.55], "no": "3"},
	"mess": {"name": "Mess hall", "short": "MESS", "lo": Vector3i(12, 0, 1), "hi": Vector3i(15, 0, 3), "front": [Vector3i(13, 0, 3), Vector3i(0, 0, 1)],
		"back": [Vector3i(14, 0, 1), Vector3i(0, 0, -1)], "breaker": [Vector3i(14, 0, 3), Vector3i(0, 0, 1), 0.55], "no": "5"},
	"workshop": {"name": "Workshop", "short": "WORKSHOP", "lo": Vector3i(18, 0, 1), "hi": Vector3i(21, 0, 4), "front": [Vector3i(19, 0, 4), Vector3i(0, 0, 1)],
		"breaker": [Vector3i(21, 0, 4), Vector3i(0, 0, 1), 0.3], "no": "6"},
	"power": {"name": "Power house", "short": "POWER HOUSE", "lo": Vector3i(24, 0, 1), "hi": Vector3i(27, 1, 4), "front": [Vector3i(25, 0, 4), Vector3i(0, 0, 1)],
		"back": [Vector3i(26, 0, 1), Vector3i(0, 0, -1)], "breaker": [Vector3i(26, 0, 4), Vector3i(0, 0, 1), -0.2], "no": "1"},
	"admin": {"name": "Administration", "short": "ADMINISTRATION", "lo": Vector3i(2, 0, 8), "hi": Vector3i(5, 1, 10), "front": [Vector3i(3, 0, 8), Vector3i(0, 0, -1)],
		"breaker": [Vector3i(4, 0, 8), Vector3i(0, 0, -1), 0.0], "no": "2"},
	"lab": {"name": "Materials lab", "short": "MATERIALS LAB", "lo": Vector3i(10, 0, 8), "hi": Vector3i(12, 0, 10), "front": [Vector3i(11, 0, 8), Vector3i(0, 0, -1)],
		"breaker": [Vector3i(12, 0, 8), Vector3i(0, 0, -1), 0.2], "no": "7"},
	"dock": {"name": "Dock office", "short": "DOCK", "lo": Vector3i(22, 0, 10), "hi": Vector3i(23, 0, 11), "front": [Vector3i(22, 0, 10), Vector3i(0, 0, -1)],
		"breaker": [Vector3i(23, 0, 10), Vector3i(0, 0, -1), 0.0], "no": "8"},
}
## The order breakers and lights are listed in, west to east then the south row.
const ORDER := ["dorm_b", "dorm_a", "mess", "workshop", "power", "admin", "lab", "dock"]
const TUBE_Y := 0
const TUBE_Z := 0
const TUBE_X := Vector2i(0, 27)
const TUBE_GAP := Vector2i(16, 17)                 ## the roof came down here: open to the sea, debris on the floor

## Rooms with gas in them: the upper floors, reached through an open hatch from the flooded floor below.
## water: metres of water standing on the floor. pp: partial pressures O2, N2, CO2, He, H2 in kPa at the town's depth (scaled to
## whatever the sea gives there). hatch: the cell above the open floor hatch.
const TRAPPED := {
	"dorm_a_up": {"name": "Dormitory A, upper floor", "lo": Vector3i(8, 1, 1), "hi": Vector3i(9, 1, 2), "hatch": Vector3i(9, 1, 1), "water": 1.82,
		"pp": [13.0, 140.0, 2.3, -1.0, 0.0]},                              # stale heliox: thin, headachy, survivable for a while
	"dorm_b_up": {"name": "Dormitory B, upper floor", "lo": Vector3i(0, 1, 1), "hi": Vector3i(3, 1, 2), "hatch": Vector3i(0, 1, 1), "water": 0.45,
		"pp": [3.0, 200.0, 300.0, -1.0, 110.0]},                           # well gas thinned with dormitory air: no oxygen, deadly CO2
	"admin_up": {"name": "Records room", "lo": Vector3i(2, 1, 8), "hi": Vector3i(5, 1, 10), "hatch": Vector3i(5, 1, 10), "water": 0.3,
		"pp": [0.4, 360.0, 1100.0, -1.0, 400.0]},                          # the north well's gas itself: CO2, helium, hydrogen, no oxygen
}
## The window of dormitory A's upper floor that let go: gas sits only above it until it is welded.
const DA_WINDOW := [Vector3i(9, 1, 2), Vector3i(0, 0, 1)]
## Dormitory A's upper floor was cut in two by a bulkhead (x between these cells): the east half is the room with gas.
const DA_BULKHEAD := [Vector3i(7, 1, 1), Vector3i(7, 1, 2)]

## Cells of a box, inclusive.
static func cells(lo: Vector3i, hi: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1): out.append(Vector3i(x, y, z))
	return out
static func building_cells(id: String) -> Array[Vector3i]: return cells(B[id].lo, B[id].hi)
static func tube_cells() -> Array[Vector3i]: return cells(Vector3i(TUBE_X.x, TUBE_Y, TUBE_Z), Vector3i(TUBE_X.y, TUBE_Y, TUBE_Z))
static func in_gap(c: Vector3i) -> bool: return c.z == TUBE_Z and c.y == TUBE_Y and c.x >= TUBE_GAP.x and c.x <= TUBE_GAP.y
## Which building a cell belongs to, "tube", or "".
static func owner_of(c: Vector3i) -> String:
	for id: String in B:
		var lo: Vector3i = B[id].lo; var hi: Vector3i = B[id].hi
		if c.x >= lo.x and c.x <= hi.x and c.y >= lo.y and c.y <= hi.y and c.z >= lo.z and c.z <= hi.z: return id
	if c.z == TUBE_Z and c.y == TUBE_Y and c.x >= TUBE_X.x and c.x <= TUBE_X.y: return "tube"
	return ""
## Footprints in cells (x0, z0, width, depth) of everything that must stand on level ground: the buildings, the tube, the street.
static func footprints() -> Array[Rect2]:
	var out: Array[Rect2] = [Rect2(0, 5, 32, 3)]
	for id: String in B:
		var lo: Vector3i = B[id].lo; var hi: Vector3i = B[id].hi
		out.append(Rect2(lo.x, lo.z, hi.x - lo.x + 1, hi.z - lo.z + 1))
	out.append(Rect2(TUBE_X.x, TUBE_Z, TUBE_X.y - TUBE_X.x + 1, 1))
	return out
