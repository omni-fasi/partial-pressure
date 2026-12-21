class_name Line
extends RefCounted
## A pipe or cable run by the player between two ends. An end is {"dev": uid, "port": index} or {"line": uid} (a tee).

const TIERS := {
	"power": [ {"name": "Cable", "cap": 5000.0, "cost": 1}, {"name": "Heavy cable", "cap": 50000.0, "cost": 2} ],
	"gas":   [ {"name": "Gas pipe", "cap": 6000.0, "cost": 1}, {"name": "High-pressure pipe", "cap": 30000.0, "cost": 2} ],
	"water": [ {"name": "Water pipe", "cap": 6000.0, "cost": 1} ],
	"data":  [ {"name": "Data cable", "cap": 0.0, "cost": 1} ],
}
var uid := 0
var type := "gas"
var tier := 0
var a := {}
var b := {}
var points := PackedVector3Array()   ## structure-local polyline, first point at end a, last at end b
var length := 0.0
var broken := false
var net: Net

func setup(points_: PackedVector3Array) -> void:
	points = points_; length = 0.0
	for i in range(1, points.size()): length += points[i].distance_to(points[i - 1])
func capacity() -> float: return TIERS[type][tier].cap
func volume() -> float: return maxf(length, 0.25) * 0.02
func to_data() -> Array: return [uid, type, tier, a, b, points, broken]
static func from_data(d: Array) -> Line:
	var l := Line.new(); l.uid = d[0]; l.type = d[1]; l.tier = d[2]; l.a = d[3]; l.b = d[4]; l.setup(d[5]); l.broken = d[6]
	return l
