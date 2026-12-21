extends Node3D
## The only thing the control machines draw themselves: the bunk's night clock.
const OUT := "/tmp/claude-1000/s/906258323848/scratchpad/devices_control/"
var T
func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	Sim.reset(Vector3(0, -24, 0)); Sim.time = 0.55 * Defs.DAY_LENGTH
	var bed: Device = Sim.base.add_device("bed", Transform3D.IDENTITY)
	var veil: CanvasLayer = bed._veil()
	await bed._fade(veil, 1.0)
	await T.shot(OUT + "bunk.png", 4)
	veil.queue_free()
